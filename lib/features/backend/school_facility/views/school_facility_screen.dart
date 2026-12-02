import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/school_facility_controller.dart';
import '../widgets/facility_extended_modals.dart';
import '../widgets/facility_media_widgets.dart';
import '../widgets/facility_ops_modals.dart';
import '../widgets/facility_tab_views.dart';

class SchoolFacilityScreen extends StatefulWidget {
  const SchoolFacilityScreen({super.key});

  @override
  State<SchoolFacilityScreen> createState() => _SchoolFacilityScreenState();
}

class _SchoolFacilityScreenState extends State<SchoolFacilityScreen> {
  late final SchoolFacilityController controller;
  final TextEditingController _searchTX = TextEditingController();
  final TextEditingController _transferScanTX = TextEditingController();
  final TextEditingController _loanScanTX = TextEditingController();
  final TextEditingController _loanFilterSearchTX = TextEditingController();
  final TextEditingController _returnScanTX = TextEditingController();
  final TextEditingController _returnFilterSearchTX = TextEditingController();
  final ValueNotifier<String> _transferQueryVN = ValueNotifier<String>('');
  final ValueNotifier<String> _loanQueryVN = ValueNotifier<String>('');
  final ValueNotifier<String> _returnQueryVN = ValueNotifier<String>('');

  // Soft Palette senada dengan Attendance Report
  static const Color _blueAccent = Color(0xFF5B8DEF);
  static const Color _emeraldAccent = Color(0xFF23C16B);
  static const Color _amberAccent = Color(0xFFF6C23E);
  static const Color _roseAccent = Color(0xFFE56A63);
  static const Color _violetAccent = Color(0xFF8B5CF6);
  static const Color _tealAccent = Color(0xFF0D9488);
  static const Color _slateAccent = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    controller = Get.put(SchoolFacilityController());
  }

  @override
  void dispose() {
    _searchTX.dispose();
    _transferScanTX.dispose();
    _loanScanTX.dispose();
    _loanFilterSearchTX.dispose();
    _returnScanTX.dispose();
    _returnFilterSearchTX.dispose();
    _transferQueryVN.dispose();
    _loanQueryVN.dispose();
    _returnQueryVN.dispose();
    Get.delete<SchoolFacilityController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: isMobile
                ? BorderRadius.zero
                : const BorderRadius.vertical(top: Radius.circular(24)),
            border: isDesktop
                ? Border.all(color: AppTheme.borderColor(context), width: 0.9)
                : null,
            boxShadow: isMobile
                ? const []
                : [
                    BoxShadow(
                      color: theme.shadowColor.withOpacity(0.015),
                      blurRadius: 15,
                      offset: const Offset(0, -2),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: isMobile
                ? BorderRadius.zero
                : const BorderRadius.vertical(top: Radius.circular(24)),
            child: Obx(() {
              if (!controller.canAccessFacilities) {
                return _buildRestrictedAccessView(context);
              }
              if (controller.isLoading.value) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LoadingAnimationWidget(),
                      const SizedBox(height: 10),
                      Text(
                        AppHelper.translate('facility_loading'),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                  ),
                );
              }

              final double pad = isDesktop ? 22 : 12;
              return RefreshIndicator(
                color: _blueAccent,
                onRefresh: () => controller.loadHubData(forceRefresh: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    pad,
                    pad,
                    pad,
                    MediaQuery.of(context).padding.bottom +
                        (isMobile ? 108 : 36),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context, isMobile: isMobile),
                      const SizedBox(height: 12),
                      _buildKpiGrid(context, isMobile: isMobile),
                      const SizedBox(height: 12),
                      _buildTabStrip(context),
                      const SizedBox(height: 12),
                      _buildActiveTabContent(
                        context,
                        isMobile: isMobile,
                        isDesktop: isDesktop,
                      ),
                    ],
                  ),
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
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 0.9,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _roseAccent.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Remix.shield_keyhole_line,
                  size: 24,
                  color: _roseAccent,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate('facility_access_restricted_title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMain(context),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                AppHelper.translate('facility_access_restricted_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSub(context),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. HEADER RINGKAS (3 TOMBOL UTAMA JELAS: SCAN QR, CETAK & EXCEL, + BARANG MASUK)
  // ===========================================================================
  Future<void> _openReceiveGoodsModal(
    BuildContext context, {
    FacilityAssetModel? initialAssetForRestock,
  }) async {
    await FacilityReceiptFormDialog.show(
      context: context,
      controller: controller,
      initialAssetForRestock: initialAssetForRestock,
      onQuickAddCategory: () => _showCategoryFormDialog(context),
      onQuickAddFunding: () => _showFundingSourceFormDialog(context),
      onQuickAddRoom: () =>
          FacilityRoomFormDialog.show(context: context, controller: controller),
    );
  }

  Widget _buildHeader(BuildContext context, {required bool isMobile}) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('school_facilities'),
          style: TextStyle(
            fontSize: isMobile ? 16 : 18.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMain(context),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate('school_facilities_subtitle'),
          style: TextStyle(
            fontSize: 11.8,
            color: AppTheme.textSub(context),
            height: 1.3,
          ),
        ),
      ],
    );

    final refreshBtn = _buildCompactBtn(
      context,
      icon: Remix.refresh_line,
      onTap: () => controller.loadHubData(forceRefresh: true),
    );

    final primaryActionRow = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildCompactBtn(
            context,
            icon: Remix.qr_scan_2_line,
            label: AppHelper.translate('facility_scan_qr'),
            accent: _violetAccent,
            onTap: () => _showQrScannerModal(context, mode: 'auto'),
          ),
          const SizedBox(width: 7),
          Obx(
            () => _buildCompactBtn(
              context,
              icon: Remix.printer_line,
              label:
                  (controller.isPrintingLabels.value ||
                      controller.isExportingPdf.value)
                  ? 'PDF...'
                  : AppHelper.translate('facility_print_menu'),
              accent: _blueAccent,
              onTap:
                  (controller.isPrintingLabels.value ||
                      controller.isExportingPdf.value)
                  ? null
                  : () => _showModernPrintMenuSheet(context),
            ),
          ),
          const SizedBox(width: 7),
          _buildCompactBtn(
            context,
            icon: Remix.add_line,
            label: AppHelper.translate('facility_receive_button'),
            filledColor: _tealAccent,
            onTap: () => _openReceiveGoodsModal(context),
          ),
          if (!isMobile) ...[const SizedBox(width: 7), refreshBtn],
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 8),
              refreshBtn,
            ],
          ),
          const SizedBox(height: 10),
          primaryActionRow,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        primaryActionRow,
      ],
    );
  }

  Widget _buildCompactBtn(
    BuildContext context, {
    required IconData icon,
    String? label,
    Color? accent,
    Color? filledColor,
    VoidCallback? onTap,
  }) {
    final bool isFilled = filledColor != null;
    final Color fg = isFilled
        ? Colors.white
        : (accent ?? AppTheme.textMain(context));
    final Color bg = isFilled
        ? filledColor
        : (accent != null
              ? accent.withOpacity(0.1)
              : AppTheme.subtleBg(context));
    final Color bd = isFilled
        ? filledColor
        : (accent != null
              ? accent.withOpacity(0.28)
              : AppTheme.borderColor(context));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: EdgeInsets.symmetric(horizontal: label == null ? 10 : 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: bd, width: 0.9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              if (label != null) ...[
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. 4 KARTU RINGKASAN UTAMA (BERSIH & LANGSUNG TERBACA)
  // ===========================================================================
  Widget _buildKpiGrid(BuildContext context, {required bool isMobile}) {
    final total = controller.kpiTotalAssets.value;
    final issueTotal =
        controller.kpiMinorDamageCount.value +
        controller.kpiHeavyDamageCount.value +
        controller.kpiMaintenanceCount.value +
        controller.kpiLostCount.value;
    final curSemShort = controller.formatSemesterLabel(
      FacilitySemesterHelper.currentAcademicYear(),
      FacilitySemesterHelper.currentSemester(),
      shortLabel: true,
    );

    final cards = [
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_total_assets'),
        value: '$total',
        subtitle:
            '${controller.kpiAvailableCount.value} ${AppHelper.translate("facility_status_available")} • ${controller.formatRupiah(controller.kpiTotalAssetValue.value)}',
        icon: Remix.box_3_line,
        accent: _blueAccent,
        onTap: () {
          controller.selectedConditionFilter.value = 'all';
          controller.selectedStatusFilter.value = 'all';
          controller.selectedSemesterFilter.value = 'all';
          controller.applyAssetFilters();
          controller.activeTab.value = 0;
        },
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_kpi_received_semester'),
        value: '+${controller.kpiCurrentSemReceivedUnits.value}',
        subtitle:
            '$curSemShort • ${controller.formatRupiah(controller.kpiCurrentSemReceivedValue.value)}',
        icon: Remix.archive_drawer_line,
        accent: _tealAccent,
        onTap: () => controller.activeTab.value = 1,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_status_borrowed'),
        value: '${controller.kpiBorrowedCount.value}',
        subtitle: controller.kpiOverdueLoansCount.value > 0
            ? '${controller.kpiOverdueLoansCount.value} ${AppHelper.translate("facility_overdue")}'
            : '${controller.kpiReturnedLoansCount.value} ${AppHelper.translate("facility_tab_returns")}',
        icon: Remix.hand_coin_line,
        accent: controller.kpiOverdueLoansCount.value > 0
            ? _roseAccent
            : _amberAccent,
        onTap: () {
          controller.circulationSubTab.value = 0;
          controller.activeTab.value = 2;
        },
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_damaged_or_maintenance'),
        value: '$issueTotal',
        subtitle:
            '${controller.kpiActiveServiceTickets.value} ${AppHelper.translate("facility_status_maintenance")} • ${controller.kpiLostCount.value} ${AppHelper.translate("facility_cond_lost")}',
        icon: Remix.tools_line,
        accent: issueTotal > 0 ? _roseAccent : _emeraldAccent,
        onTap: () {
          controller.manageSubTab.value = 1;
          controller.activeTab.value = 3;
        },
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 8),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 8),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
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
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.cardBg(context),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 15, color: accent),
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
            const SizedBox(height: 9),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMain(context),
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.8,
                color: AppTheme.textSub(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. NAVIGASI RINGKAS 6 TAB BAHASA SEHARI-HARI (MUDAH DIPAHAMI SIAPA SAJA)
  // ===========================================================================
  Widget _buildTabStrip(BuildContext context) {
    final activeAssetCount = controller.assets
        .where((a) => a.status != 'disposed')
        .length;
    final masterCount =
        controller.categories.length +
        controller.fundingSources.length +
        controller.rooms.length;

    final tabs = [
      (
        idx: 0,
        icon: Remix.box_3_line,
        label:
            '${AppHelper.translate("facility_tab_inventory")} ($activeAssetCount)',
      ),
      (
        idx: 1,
        icon: Remix.archive_drawer_line,
        label:
            '${AppHelper.translate("facility_tab_receipts")} (${controller.kpiActiveReceiptsCount.value})',
      ),
      (
        idx: 2,
        icon: Remix.hand_coin_line,
        label:
            '${AppHelper.translate("facility_tab_circulation")} (${controller.kpiBorrowedCount.value})',
      ),
      (
        idx: 3,
        icon: Remix.tools_line,
        label: AppHelper.translate('facility_tab_manage'),
      ),
      (
        idx: 4,
        icon: Remix.building_2_line,
        label: '${AppHelper.translate("facility_tab_master")} ($masterCount)',
      ),
      (
        idx: 5,
        icon: Remix.file_chart_line,
        label: AppHelper.translate('facility_tab_reports'),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (int i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => controller.activeTab.value = tabs[i].idx,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: controller.activeTab.value == tabs[i].idx
                      ? _blueAccent
                      : AppTheme.subtleBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: controller.activeTab.value == tabs[i].idx
                        ? _blueAccent
                        : AppTheme.borderColor(context),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tabs[i].icon,
                      size: 14.5,
                      color: controller.activeTab.value == tabs[i].idx
                          ? Colors.white
                          : AppTheme.textSub(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tabs[i].label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: controller.activeTab.value == tabs[i].idx
                            ? Colors.white
                            : AppTheme.textMain(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveTabContent(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    switch (controller.activeTab.value) {
      case 1:
        return FacilityReceiptsTabView(
          controller: controller,
          onReceiveGoods: () => _openReceiveGoodsModal(context),
          onBulkImport: () => FacilityBulkImportDialog.show(
            context: context,
            controller: controller,
          ),
        );
      case 2:
        return _buildCirculationTab(context, isMobile: isMobile);
      case 3:
        return FacilityManageTabView(
          controller: controller,
          transferSectionBuilder: () =>
              _buildTransfersTab(context, isMobile: isMobile),
          logsSectionBuilder: () => _buildLogsTab(context),
          onAddMaintenance: () => FacilityMaintenanceCreateDialog.show(
            context: context,
            controller: controller,
            onQuickAddFunding: () => _showFundingSourceFormDialog(context),
          ),
          onCompleteMaintenance: (ticket) =>
              FacilityMaintenanceCompleteDialog.show(
                context: context,
                controller: controller,
                ticket: ticket,
              ),
          onStartOpname: () => FacilityStockOpnameFormDialog.show(
            context: context,
            controller: controller,
          ),
          onAddDisposal: () => FacilityDisposalFormDialog.show(
            context: context,
            controller: controller,
          ),
        );
      case 4:
        return FacilityMasterDataTabView(
          controller: controller,
          onAddCategory: () => _showCategoryFormDialog(context),
          onEditCategory: (c) => _showCategoryFormDialog(context, existing: c),
          onDeleteCategory: (c) => controller.deleteCategory(c, context),
          onAddFunding: () => _showFundingSourceFormDialog(context),
          onEditFunding: (f) =>
              _showFundingSourceFormDialog(context, existing: f),
          onDeleteFunding: (f) => controller.deleteFundingSource(f, context),
          onAddRoom: () => FacilityRoomFormDialog.show(
            context: context,
            controller: controller,
          ),
          onEditRoom: (r) => FacilityRoomFormDialog.show(
            context: context,
            controller: controller,
            existing: r,
          ),
          onDeleteRoom: (r) => controller.deleteRoom(r, context),
        );
      case 5:
        return _buildReportsTab(context, isDesktop: isDesktop);
      default:
        return _buildInventoryTab(context, isMobile: isMobile);
    }
  }

  /// TAB 2: PINJAM & KEMBALI TERPADU (Sedang Dipinjam | Riwayat Kembali)
  Widget _buildCirculationTab(BuildContext context, {required bool isMobile}) {
    final sub = controller.circulationSubTab.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildSelectablePill(
              context,
              label:
                  '${AppHelper.translate("facility_tab_loans")} (${controller.activeLoansList.length})',
              selected: sub == 0,
              onTap: () => controller.circulationSubTab.value = 0,
            ),
            const SizedBox(width: 8),
            _buildSelectablePill(
              context,
              label:
                  '${AppHelper.translate("facility_tab_returns")} (${controller.kpiReturnedLoansCount.value})',
              selected: sub == 1,
              onTap: () => controller.circulationSubTab.value = 1,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (sub == 0)
          _buildLoansTab(context, isMobile: isMobile)
        else
          _buildReturnsTab(context, isMobile: isMobile),
      ],
    );
  }

  // ===========================================================================
  // TAB 0: DAFTAR BARANG (PANDUAN SETUP + FILTER + KARTU RINGKAS & BERSIH)
  // ===========================================================================
  Widget _buildInventoryTab(BuildContext context, {required bool isMobile}) {
    final items = controller.filteredAssets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FacilitySetupGuideBanner(
          controller: controller,
          onAddCategory: () => _showCategoryFormDialog(context),
          onAddFunding: () => _showFundingSourceFormDialog(context),
          onAddRoom: () => FacilityRoomFormDialog.show(
            context: context,
            controller: controller,
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: isMobile ? double.infinity : 360,
              height: 38,
              child: TextField(
                controller: _searchTX,
                onChanged: controller.setSearchQuery,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w400,
                  color: AppTheme.textMain(context),
                ),
                decoration: _compactSearchDeco(
                  context,
                  AppHelper.translate('facility_search_hint'),
                ),
              ),
            ),
            const SizedBox(height: 9),
            SizedBox(
              height: 33,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildFilterSheetPill(
                    context,
                    icon: Remix.calendar_event_line,
                    label: controller.selectedSemesterFilter.value == 'all'
                        ? AppHelper.translate('facility_all_semesters')
                        : controller.formatSemesterKeyLabel(
                            controller.selectedSemesterFilter.value,
                            shortLabel: true,
                          ),
                    isActive: controller.selectedSemesterFilter.value != 'all',
                    onTap: () => _showFilterPickerSheet(
                      context,
                      title: AppHelper.translate(
                        'facility_filter_semester_title',
                      ),
                      currentValue: controller.selectedSemesterFilter.value,
                      options: [
                        (
                          value: 'all',
                          label: AppHelper.translate('facility_all_semesters'),
                        ),
                        ...controller.availableSemesterKeys.map(
                          (sk) => (
                            value: sk,
                            label: controller.formatSemesterKeyLabel(sk),
                          ),
                        ),
                      ],
                      onSelected: (v) {
                        controller.selectedSemesterFilter.value = v;
                        controller.applyAssetFilters();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildFilterSheetPill(
                    context,
                    icon: Remix.price_tag_3_line,
                    label: controller.selectedCategoryId.value == 'all'
                        ? AppHelper.translate('facility_all_categories')
                        : (controller.categories
                                  .firstWhereOrNull(
                                    (c) =>
                                        c.id ==
                                        controller.selectedCategoryId.value,
                                  )
                                  ?.name ??
                              AppHelper.translate('facility_all_categories')),
                    isActive: controller.selectedCategoryId.value != 'all',
                    onTap: () => _showFilterPickerSheet(
                      context,
                      title: AppHelper.translate('facility_category_label'),
                      currentValue: controller.selectedCategoryId.value,
                      options: [
                        (
                          value: 'all',
                          label: AppHelper.translate('facility_all_categories'),
                        ),
                        ...controller.categories.map(
                          (c) => (value: c.id, label: '${c.code} - ${c.name}'),
                        ),
                      ],
                      onSelected: (v) {
                        controller.selectedCategoryId.value = v;
                        controller.applyAssetFilters();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildFilterSheetPill(
                    context,
                    icon: Remix.shield_check_line,
                    label: controller.selectedConditionFilter.value == 'all'
                        ? AppHelper.translate('facility_all_conditions')
                        : controller.conditionLabel(
                            controller.selectedConditionFilter.value,
                          ),
                    isActive: controller.selectedConditionFilter.value != 'all',
                    onTap: () => _showFilterPickerSheet(
                      context,
                      title: AppHelper.translate('facility_condition'),
                      currentValue: controller.selectedConditionFilter.value,
                      options: [
                        (
                          value: 'all',
                          label: AppHelper.translate('facility_all_conditions'),
                        ),
                        (
                          value: 'good',
                          label: controller.conditionLabel('good'),
                        ),
                        (
                          value: 'minor_damage',
                          label: controller.conditionLabel('minor_damage'),
                        ),
                        (
                          value: 'heavy_damage',
                          label: controller.conditionLabel('heavy_damage'),
                        ),
                        (
                          value: 'lost',
                          label: controller.conditionLabel('lost'),
                        ),
                      ],
                      onSelected: (v) {
                        controller.selectedConditionFilter.value = v;
                        controller.applyAssetFilters();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildFilterSheetPill(
                    context,
                    icon: Remix.checkbox_blank_circle_line,
                    label: controller.selectedStatusFilter.value == 'all'
                        ? AppHelper.translate('facility_all_statuses')
                        : controller.statusLabel(
                            controller.selectedStatusFilter.value,
                          ),
                    isActive: controller.selectedStatusFilter.value != 'all',
                    onTap: () => _showFilterPickerSheet(
                      context,
                      title: AppHelper.translate('status'),
                      currentValue: controller.selectedStatusFilter.value,
                      options: [
                        (
                          value: 'all',
                          label: AppHelper.translate('facility_all_statuses'),
                        ),
                        (
                          value: 'available',
                          label: controller.statusLabel('available'),
                        ),
                        (
                          value: 'borrowed',
                          label: controller.statusLabel('borrowed'),
                        ),
                        (
                          value: 'maintenance',
                          label: controller.statusLabel('maintenance'),
                        ),
                        (
                          value: 'disposed',
                          label: controller.statusLabel('disposed'),
                        ),
                      ],
                      onSelected: (v) {
                        controller.selectedStatusFilter.value = v;
                        controller.applyAssetFilters();
                      },
                    ),
                  ),
                  if (controller.uniqueLocations.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    _buildFilterSheetPill(
                      context,
                      icon: Remix.map_pin_2_line,
                      label: controller.selectedLocationFilter.value == 'all'
                          ? AppHelper.translate('facility_all_locations')
                          : controller.selectedLocationFilter.value,
                      isActive:
                          controller.selectedLocationFilter.value != 'all',
                      onTap: () => _showFilterPickerSheet(
                        context,
                        title: AppHelper.translate('facility_location'),
                        currentValue: controller.selectedLocationFilter.value,
                        options: [
                          (
                            value: 'all',
                            label: AppHelper.translate(
                              'facility_all_locations',
                            ),
                          ),
                          ...controller.uniqueLocations.map(
                            (loc) => (value: loc, label: loc),
                          ),
                        ],
                        onSelected: (v) {
                          controller.selectedLocationFilter.value = v;
                          controller.applyAssetFilters();
                        },
                      ),
                    ),
                  ],
                  if (controller.selectedSemesterFilter.value != 'all' ||
                      controller.selectedCategoryId.value != 'all' ||
                      controller.selectedConditionFilter.value != 'all' ||
                      controller.selectedStatusFilter.value != 'all' ||
                      controller.selectedLocationFilter.value != 'all') ...[
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        controller.selectedSemesterFilter.value = 'all';
                        controller.selectedCategoryId.value = 'all';
                        controller.selectedConditionFilter.value = 'all';
                        controller.selectedStatusFilter.value = 'all';
                        controller.selectedLocationFilter.value = 'all';
                        controller.applyAssetFilters();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _roseAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _roseAccent.withOpacity(0.28),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Remix.close_line,
                              size: 13,
                              color: _roseAccent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('reset'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _roseAccent,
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
        const SizedBox(height: 12),
        if (items.isEmpty)
          _buildEmptyStateCard(
            context,
            icon: Remix.box_3_line,
            text: AppHelper.translate('facility_empty_assets'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, idx) => _buildAssetCard(context, items[idx]),
          ),
      ],
    );
  }

  void _openAssetDetailModal(BuildContext context, FacilityAssetModel a) {
    FacilityAssetDetailDialog.show(
      context: context,
      controller: controller,
      asset: a,
      onRestock: () =>
          _openReceiveGoodsModal(context, initialAssetForRestock: a),
      onBorrow: () => _showBorrowAssetDialog(context, a),
      onTransfer: () => _showTransferAssetDialog(context, a),
      onMaintenance: () => FacilityMaintenanceCreateDialog.show(
        context: context,
        controller: controller,
        initialAsset: a,
        onQuickAddFunding: () => _showFundingSourceFormDialog(context),
      ),
      onDamage: () => _showRecordDamageDialog(context, a),
      onEdit: () => _showAssetFormDialog(context, existing: a),
      onDispose: () => FacilityDisposalFormDialog.show(
        context: context,
        controller: controller,
        initialAsset: a,
      ),
      onQr: () => _showQrPreviewDialog(context, a),
      onDelete: () => _confirmDeleteAsset(context, a),
    );
  }

  /// Kartu Barang Lapang & Mudah Dibaca: Info Inti + 3 Tombol Utama (Pinjam, QR, Detail & Aksi)
  Widget _buildAssetCard(BuildContext context, FacilityAssetModel a) {
    final semShort = controller.formatSemesterLabel(
      a.effectiveAcademicYear,
      a.effectiveSemester,
      shortLabel: true,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _openAssetDetailModal(context, a),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FacilityAssetThumbnail(
                  imageUrls: a.allImageUrls,
                  fallbackInitial: AppHelper.getInitials(a.name),
                  title: a.name,
                  subtitle: '${a.assetCode} • ${a.locationName}',
                  size: 56,
                  accentColor: _blueAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMain(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${a.assetCode}  •  ${a.locationName.isNotEmpty ? a.locationName : "-"}  •  $semShort',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          _buildBadge(
                            '${AppHelper.translate("facility_status_available")}: ${a.availableQty}/${a.quantity} ${a.effectiveUnit}',
                            a.availableQty > 0 ? _emeraldAccent : _roseAccent,
                          ),
                          if (a.borrowedQty > 0)
                            _buildBadge(
                              '${AppHelper.translate("facility_status_borrowed")}: ${a.borrowedQty}',
                              _amberAccent,
                            ),
                          if (a.totalDamagedOrLostQty > 0 ||
                              a.maintenanceQty > 0)
                            _buildBadge(
                              '${AppHelper.translate("facility_damaged_short")}: ${a.totalDamagedOrLostQty + a.maintenanceQty}',
                              _roseAccent,
                            ),
                          if (a.categoryName.isNotEmpty)
                            _buildBadge(a.categoryName, _slateAccent),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: AppTheme.borderColor(context)),
          const SizedBox(height: 9),
          Row(
            children: [
              if (a.availableQty > 0) ...[
                _buildSmallChipAction(
                  context,
                  icon: Remix.hand_coin_line,
                  label: AppHelper.translate('facility_borrow_btn'),
                  color: _emeraldAccent,
                  onTap: () => _showBorrowAssetDialog(context, a),
                ),
                const SizedBox(width: 7),
              ],
              _buildSmallChipAction(
                context,
                icon: Remix.qr_code_line,
                label: AppHelper.translate('facility_qr_label'),
                color: _violetAccent,
                onTap: () => _showQrPreviewDialog(context, a),
              ),
              const Spacer(),
              _buildSmallChipAction(
                context,
                icon: Remix.file_list_3_line,
                label: AppHelper.translate('facility_detail_actions_btn'),
                color: _blueAccent,
                onTap: () => _openAssetDetailModal(context, a),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 1: PERPINDAHAN / MUTASI BARANG (TERPISAH DARI PEMINJAMAN!)
  // ===========================================================================
  Widget _buildTransfersTab(BuildContext context, {required bool isMobile}) {
    final list = controller.filteredTransfers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quick Scan QR for Official Transfer (Fakultas A -> Fakultas B)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 0.85,
            ),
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
                          AppHelper.translate('facility_transfer_scan_title'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate('facility_transfer_scan_sub'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildCompactBtn(
                    context,
                    icon: Remix.camera_line,
                    label: isMobile
                        ? null
                        : AppHelper.translate('facility_open_camera'),
                    accent: _blueAccent,
                    onTap: () => _showQrScannerModal(context, mode: 'transfer'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 35,
                      child: TextField(
                        controller: _transferScanTX,
                        onChanged: (v) => _transferQueryVN.value = v,
                        onSubmitted: (v) =>
                            _handleQrCode(context, v, mode: 'transfer'),
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w400,
                          color: AppTheme.textMain(context),
                        ),
                        decoration: _compactSearchDeco(
                          context,
                          AppHelper.translate(
                            'facility_smart_search_asset_hint',
                          ),
                          icon: Remix.qr_scan_2_line,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactBtn(
                    context,
                    icon: Remix.arrow_right_line,
                    label: AppHelper.translate('facility_process_scan'),
                    filledColor: _blueAccent,
                    onTap: () => _handleQrCode(
                      context,
                      _transferScanTX.text,
                      mode: 'transfer',
                    ),
                  ),
                ],
              ),
              ValueListenableBuilder<String>(
                valueListenable: _transferQueryVN,
                builder: (ctx, q, _) {
                  final matches = controller.searchAssetsSmart(q);
                  if (matches.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg(ctx),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.borderColor(ctx),
                        width: 0.85,
                      ),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: matches.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: AppTheme.borderColor(ctx)),
                      itemBuilder: (_, i) {
                        final a = matches[i];
                        return ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -3),
                          title: Text(
                            '${a.name} (${a.assetCode})',
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            '${a.locationName} • Qty: ${a.quantity}',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          trailing: _buildBadge(
                            AppHelper.translate('facility_transfer_btn'),
                            _blueAccent,
                          ),
                          onTap: () {
                            _transferScanTX.clear();
                            _transferQueryVN.value = '';
                            _showTransferAssetDialog(context, a);
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
          _buildEmptyStateCard(
            context,
            icon: Remix.arrow_left_right_line,
            text: AppHelper.translate('facility_empty_transfers'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final tr = list[idx];
              final dt = tr.timestampMs > 0
                  ? DateFormat('dd MMM yyyy • HH:mm').format(
                      DateTime.fromMillisecondsSinceEpoch(tr.timestampMs),
                    )
                  : '-';
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.borderColor(context),
                    width: 0.85,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _buildBadge(tr.assetCode, _blueAccent),
                        const SizedBox(width: 6),
                        _buildBadge(
                          AppHelper.translate('facility_log_move'),
                          _tealAccent,
                        ),
                        const Spacer(),
                        Text(
                          dt,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr.assetName,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${tr.fromLocation.isNotEmpty ? tr.fromLocation : "-"}  →  ${tr.toLocation.isNotEmpty ? tr.toLocation : "-"}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _blueAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (tr.relatedUserName.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${AppHelper.translate("facility_pic_label")}: ${tr.relatedUserName}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMain(context),
                        ),
                      ),
                    ],
                    if (tr.notes.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        tr.notes,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                    if (tr.evidenceImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: tr.evidenceImageUrls,
                        label: AppHelper.translate('facility_evidence_photos'),
                        lightboxTitle: '${tr.assetName} (${tr.assetCode})',
                        lightboxSubtitle:
                            '${tr.fromLocation} → ${tr.toLocation} • $dt',
                        accentColor: _blueAccent,
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ===========================================================================
  // TAB 2: PEMINJAMAN BARANG (KHUSUS LOKET PINJAM BARU & DAFTAR PINJAMAN AKTIF)
  // ===========================================================================
  Widget _buildLoansTab(BuildContext context, {required bool isMobile}) {
    final loansList = controller.filteredLoans;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Loket Peminjaman Cepat (Scan QR Barang / Smart Search Barang Tersedia)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 0.85,
            ),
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
                          AppHelper.translate('facility_borrow_desk_title'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate('facility_borrow_desk_sub'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildCompactBtn(
                    context,
                    icon: Remix.camera_line,
                    label: isMobile
                        ? null
                        : AppHelper.translate('facility_open_camera'),
                    accent: _blueAccent,
                    onTap: () => _showQrScannerModal(context, mode: 'loan'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 35,
                      child: TextField(
                        controller: _loanScanTX,
                        onChanged: (v) => _loanQueryVN.value = v,
                        onSubmitted: (v) =>
                            _handleQrCode(context, v, mode: 'loan'),
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w400,
                          color: AppTheme.textMain(context),
                        ),
                        decoration: _compactSearchDeco(
                          context,
                          AppHelper.translate(
                            'facility_smart_search_asset_hint',
                          ),
                          icon: Remix.qr_scan_2_line,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactBtn(
                    context,
                    icon: Remix.arrow_right_line,
                    label: AppHelper.translate('facility_borrow_btn'),
                    filledColor: _blueAccent,
                    onTap: () =>
                        _handleQrCode(context, _loanScanTX.text, mode: 'loan'),
                  ),
                ],
              ),
              ValueListenableBuilder<String>(
                valueListenable: _loanQueryVN,
                builder: (ctx, q, _) {
                  final matchedAssets = controller.searchAssetsSmart(q);
                  if (matchedAssets.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg(ctx),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.borderColor(ctx),
                        width: 0.85,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final a in matchedAssets)
                          ListTile(
                            dense: true,
                            visualDensity: const VisualDensity(vertical: -3),
                            leading: FacilityAssetThumbnail(
                              imageUrls: a.allImageUrls,
                              fallbackInitial: AppHelper.getInitials(a.name),
                              title: a.name,
                              size: 32,
                            ),
                            title: Text(
                              '${a.name} (${a.assetCode})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${a.itemCode.isNotEmpty ? "${a.itemCode} • " : ""}${a.locationName} • ${AppHelper.translate("facility_status_available")}: ${a.availableQty}/${a.quantity}',
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            trailing: _buildBadge(
                              a.availableQty > 0
                                  ? AppHelper.translate('facility_borrow_btn')
                                  : AppHelper.translate(
                                      'facility_out_of_stock',
                                    ),
                              a.availableQty > 0 ? _blueAccent : _roseAccent,
                            ),
                            onTap: a.availableQty > 0
                                ? () {
                                    _loanScanTX.clear();
                                    _loanQueryVN.value = '';
                                    _showBorrowAssetDialog(context, a);
                                  }
                                : null,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Filter Peminjaman (Aktif / Terlambat / Semua + Bulan + Tipe Peminjam)
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 0.85,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _loanFilterSearchTX,
                onChanged: controller.setLoanSearchQuery,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMain(context),
                ),
                decoration: _compactSearchDeco(
                  context,
                  AppHelper.translate('facility_loan_filter_search_hint'),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildSelectablePill(
                      context,
                      label:
                          '${AppHelper.translate("facility_status_borrowed")} (${controller.activeLoansList.length})',
                      selected: controller.loanFilter.value == 'borrowed',
                      onTap: () {
                        controller.loanFilter.value = 'borrowed';
                        controller.applyLoanFilters();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildSelectablePill(
                      context,
                      label:
                          '${AppHelper.translate("facility_overdue")} (${controller.kpiOverdueLoansCount.value})',
                      selected: controller.loanFilter.value == 'overdue',
                      onTap: () {
                        controller.loanFilter.value = 'overdue';
                        controller.applyLoanFilters();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildSelectablePill(
                      context,
                      label: AppHelper.translate('all'),
                      selected: controller.loanFilter.value == 'all',
                      onTap: () {
                        controller.loanFilter.value = 'all';
                        controller.applyLoanFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 30,
                      child: _buildFilterSheetPill(
                        context,
                        icon: Remix.calendar_event_line,
                        label: controller.loanMonthFilter.value == 'all'
                            ? AppHelper.translate('facility_all_months')
                            : controller.formatMonthKeyLabel(
                                controller.loanMonthFilter.value,
                              ),
                        isActive: controller.loanMonthFilter.value != 'all',
                        onTap: () => _showFilterPickerSheet(
                          context,
                          title: AppHelper.translate('facility_filter_month'),
                          currentValue: controller.loanMonthFilter.value,
                          options: [
                            (
                              value: 'all',
                              label: AppHelper.translate('facility_all_months'),
                            ),
                            for (final ym in controller.availableLoanMonths)
                              (
                                value: ym,
                                label: controller.formatMonthKeyLabel(ym),
                              ),
                          ],
                          onSelected: (k) {
                            controller.loanMonthFilter.value = k;
                            controller.applyLoanFilters();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      height: 30,
                      child: _buildFilterSheetPill(
                        context,
                        icon: Remix.user_line,
                        label: controller.loanBorrowerTypeFilter.value == 'all'
                            ? AppHelper.translate('facility_all_borrowers')
                            : (controller.loanBorrowerTypeFilter.value == 'user'
                                  ? AppHelper.translate(
                                      'facility_borrower_school_user',
                                    )
                                  : AppHelper.translate(
                                      'facility_borrower_manual',
                                    )),
                        isActive:
                            controller.loanBorrowerTypeFilter.value != 'all',
                        onTap: () => _showFilterPickerSheet(
                          context,
                          title: AppHelper.translate('facility_borrower_label'),
                          currentValue: controller.loanBorrowerTypeFilter.value,
                          options: [
                            (
                              value: 'all',
                              label: AppHelper.translate(
                                'facility_all_borrowers',
                              ),
                            ),
                            (
                              value: 'user',
                              label: AppHelper.translate(
                                'facility_borrower_school_user',
                              ),
                            ),
                            (
                              value: 'manual',
                              label: AppHelper.translate(
                                'facility_borrower_manual',
                              ),
                            ),
                          ],
                          onSelected: (k) {
                            controller.loanBorrowerTypeFilter.value = k;
                            controller.applyLoanFilters();
                          },
                        ),
                      ),
                    ),
                    if (controller.loanMonthFilter.value != 'all' ||
                        controller.loanBorrowerTypeFilter.value != 'all' ||
                        controller.loanSearchQuery.value.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _buildSmallChipAction(
                        context,
                        icon: Remix.refresh_line,
                        label: AppHelper.translate('reset'),
                        color: _roseAccent,
                        onTap: () {
                          _loanFilterSearchTX.clear();
                          controller.resetLoanFilters();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (loansList.isEmpty)
          _buildEmptyStateCard(
            context,
            icon: Remix.hand_coin_line,
            text: AppHelper.translate('facility_empty_loans'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: loansList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) =>
                _buildLoanCard(context, loansList[idx], isReturnView: false),
          ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: PENGEMBALIAN BARANG (LOKET PENGEMBALIAN + ARSIP PENGEMBALIAN)
  // ===========================================================================
  Widget _buildReturnsTab(BuildContext context, {required bool isMobile}) {
    final returnsList = controller.filteredReturns;
    final pendingLoans = controller.activeLoansList;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Loket Pengembalian Cepat (Scan QR Kode Pinjam LOAN-... atau Pilih Pinjaman Aktif)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _emeraldAccent.withOpacity(0.3),
              width: 0.9,
            ),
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
                          AppHelper.translate('facility_return_desk_title'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate('facility_return_desk_sub'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildCompactBtn(
                    context,
                    icon: Remix.camera_line,
                    label: isMobile
                        ? null
                        : AppHelper.translate('facility_open_camera'),
                    accent: _emeraldAccent,
                    onTap: () => _showQrScannerModal(context, mode: 'return'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 35,
                      child: TextField(
                        controller: _returnScanTX,
                        onChanged: (v) => _returnQueryVN.value = v,
                        onSubmitted: (v) =>
                            _handleQrCode(context, v, mode: 'return'),
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w400,
                          color: AppTheme.textMain(context),
                        ),
                        decoration: _compactSearchDeco(
                          context,
                          AppHelper.translate('facility_return_scan_hint'),
                          icon: Remix.qr_scan_2_line,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactBtn(
                    context,
                    icon: Remix.checkbox_circle_line,
                    label: AppHelper.translate('facility_return_btn'),
                    filledColor: _emeraldAccent,
                    onTap: () => _handleQrCode(
                      context,
                      _returnScanTX.text,
                      mode: 'return',
                    ),
                  ),
                ],
              ),
              ValueListenableBuilder<String>(
                valueListenable: _returnQueryVN,
                builder: (ctx, q, _) {
                  final activeMatches = controller.searchActiveLoansSmart(q);
                  if (activeMatches.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg(ctx),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.borderColor(ctx),
                        width: 0.85,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final l in activeMatches)
                          ListTile(
                            dense: true,
                            visualDensity: const VisualDensity(vertical: -3),
                            leading: const Icon(
                              Remix.qr_code_line,
                              size: 16,
                              color: _emeraldAccent,
                            ),
                            title: Text(
                              '${l.loanCode} • ${l.assetName} (${l.borrowedQty} unit)',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${AppHelper.translate("facility_borrower_label")}: ${l.borrowerName}',
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            trailing: _buildBadge(
                              AppHelper.translate('facility_return_btn'),
                              _emeraldAccent,
                            ),
                            onTap: () {
                              _returnScanTX.clear();
                              _returnQueryVN.value = '';
                              _showReturnLoanDialog(context, l);
                            },
                          ),
                      ],
                    ),
                  );
                },
              ),
              if (pendingLoans.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(
                  '${AppHelper.translate("facility_pending_returns_queue")} (${pendingLoans.length})',
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSub(context),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 66,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: pendingLoans.take(12).length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final l = pendingLoans[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showReturnLoanDialog(context, l),
                        child: Container(
                          width: 230,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.cardBg(ctx),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: l.isOverdue
                                  ? _roseAccent.withOpacity(0.5)
                                  : AppTheme.borderColor(ctx),
                              width: 0.85,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${l.assetName} (${l.borrowedQty})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textMain(ctx),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${l.borrowerName} • ${l.loanCode}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: l.isOverdue
                                            ? _roseAccent
                                            : AppTheme.textSub(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: _emeraldAccent.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: const Icon(
                                  Remix.checkbox_circle_line,
                                  size: 15,
                                  color: _emeraldAccent,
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
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Filter Arsip Pengembalian
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 0.85,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _returnFilterSearchTX,
                onChanged: controller.setReturnSearchQuery,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMain(context),
                ),
                decoration: _compactSearchDeco(
                  context,
                  AppHelper.translate('facility_return_archive_search_hint'),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildSelectablePill(
                      context,
                      label: AppHelper.translate('all'),
                      selected: controller.returnConditionFilter.value == 'all',
                      onTap: () {
                        controller.returnConditionFilter.value = 'all';
                        controller.applyReturnFilters();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildSelectablePill(
                      context,
                      label: AppHelper.translate('facility_return_all_good'),
                      selected:
                          controller.returnConditionFilter.value == 'good',
                      onTap: () {
                        controller.returnConditionFilter.value = 'good';
                        controller.applyReturnFilters();
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildSelectablePill(
                      context,
                      label: AppHelper.translate('facility_return_with_issue'),
                      selected:
                          controller.returnConditionFilter.value == 'issue',
                      onTap: () {
                        controller.returnConditionFilter.value = 'issue';
                        controller.applyReturnFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 30,
                      child: _buildFilterSheetPill(
                        context,
                        icon: Remix.calendar_event_line,
                        label: controller.returnMonthFilter.value == 'all'
                            ? AppHelper.translate('facility_all_months')
                            : controller.formatMonthKeyLabel(
                                controller.returnMonthFilter.value,
                              ),
                        isActive: controller.returnMonthFilter.value != 'all',
                        onTap: () => _showFilterPickerSheet(
                          context,
                          title: AppHelper.translate('facility_filter_month'),
                          currentValue: controller.returnMonthFilter.value,
                          options: [
                            (
                              value: 'all',
                              label: AppHelper.translate('facility_all_months'),
                            ),
                            for (final ym in controller.availableLoanMonths)
                              (
                                value: ym,
                                label: controller.formatMonthKeyLabel(ym),
                              ),
                          ],
                          onSelected: (k) {
                            controller.returnMonthFilter.value = k;
                            controller.applyReturnFilters();
                          },
                        ),
                      ),
                    ),
                    if (controller.returnMonthFilter.value != 'all' ||
                        controller.returnConditionFilter.value != 'all' ||
                        controller.returnSearchQuery.value.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _buildSmallChipAction(
                        context,
                        icon: Remix.refresh_line,
                        label: AppHelper.translate('reset'),
                        color: _roseAccent,
                        onTap: () {
                          _returnFilterSearchTX.clear();
                          controller.resetReturnFilters();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (returnsList.isEmpty)
          _buildEmptyStateCard(
            context,
            icon: Remix.arrow_go_back_line,
            text: AppHelper.translate('facility_empty_returns'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: returnsList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) =>
                _buildLoanCard(context, returnsList[idx], isReturnView: true),
          ),
      ],
    );
  }

  /// Kartu Bersama Peminjaman & Pengembalian dengan Thumbnail Produk + Strip Arsip Multi-Foto
  Widget _buildLoanCard(
    BuildContext context,
    FacilityLoanModel l, {
    required bool isReturnView,
  }) {
    final isReturned = l.status == 'returned';
    final bDate = l.borrowedAtMs > 0
        ? DateFormat('dd MMM yyyy, HH:mm')
              .format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs))
        : '-';
    final dueStr = l.dueAtMs > 0
        ? DateFormat('dd MMM yyyy')
              .format(DateTime.fromMillisecondsSinceEpoch(l.dueAtMs))
        : '-';
    final rDate = l.returnedAtMs > 0
        ? DateFormat('dd MMM yyyy, HH:mm')
              .format(DateTime.fromMillisecondsSinceEpoch(l.returnedAtMs))
        : '-';
    final assetRef = controller.assets.firstWhereOrNull(
      (a) => a.id == l.assetId,
    );
    final thumbUrls = l.assetImageUrl.isNotEmpty
        ? [l.assetImageUrl]
        : (assetRef?.allImageUrls ?? const <String>[]);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: l.isOverdue
              ? _roseAccent.withOpacity(0.45)
              : AppTheme.borderColor(context),
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FacilityAssetThumbnail(
                imageUrls: thumbUrls,
                fallbackInitial: AppHelper.getInitials(l.assetName),
                title: l.assetName,
                subtitle: '${l.assetCode} • ${l.loanCode}',
                size: 48,
                accentColor: isReturnView ? _emeraldAccent : _violetAccent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        if (isReturned && l.returnCode.isNotEmpty)
                          _buildBadge(l.returnCode, _tealAccent),
                        _buildBadge(l.loanCode, _violetAccent),
                        if (l.itemCode.isNotEmpty)
                          _buildBadge(l.itemCode, _slateAccent),
                        _buildBadge(
                          '${l.borrowedQty} ${AppHelper.translate("facility_unit_short")}',
                          _blueAccent,
                        ),
                        _buildBadge(
                          isReturned
                              ? AppHelper.translate('facility_loan_returned')
                              : (l.isOverdue
                                    ? AppHelper.translate('facility_overdue')
                                    : AppHelper.translate(
                                        'facility_status_borrowed',
                                      )),
                          isReturned
                              ? _emeraldAccent
                              : (l.isOverdue ? _roseAccent : _amberAccent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${l.assetName} (${l.assetCode})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${AppHelper.translate("facility_borrower_label")}: ${l.borrowerName}${l.borrowerContact.isNotEmpty ? " (${l.borrowerContact})" : ""}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (l.purpose.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              l.purpose,
              style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
            ),
          ],
          if (isReturned) ...[
            const SizedBox(height: 5),
            Text(
              '${AppHelper.translate("facility_return_breakdown")}: ${AppHelper.translate("facility_cond_good")} ${l.returnedGoodQty} • ${AppHelper.translate("facility_cond_minor")} ${l.returnedMinorDamageQty} • ${AppHelper.translate("facility_cond_heavy")} ${l.returnedHeavyDamageQty} • ${AppHelper.translate("facility_cond_lost")} ${l.returnedLostQty}',
              style: TextStyle(
                fontSize: 10.6,
                fontWeight: FontWeight.w500,
                color: AppTheme.textMain(context),
              ),
            ),
            if (l.returnNotes.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                l.returnNotes,
                style: TextStyle(
                  fontSize: 10.8,
                  color: AppTheme.textSub(context),
                ),
              ),
            ],
          ],
          const SizedBox(height: 5),
          Text(
            isReturned
                ? 'Pinjam: $bDate • Dikembalikan: $rDate • ${l.returnOfficerName.isNotEmpty ? l.returnOfficerName : l.officerName}'
                : 'Pinjam: $bDate • Batas Kembali: $dueStr • ${l.officerName}',
            style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
          ),
          if (l.borrowImageUrls.isNotEmpty)
            FacilityEvidencePhotoStrip(
              imageUrls: l.borrowImageUrls,
              label: AppHelper.translate('facility_borrow_photos'),
              lightboxTitle: '${l.loanCode} • ${l.assetName}',
              lightboxSubtitle: '${l.borrowerName} • $bDate',
              accentColor: _blueAccent,
            ),
          if (l.returnImageUrls.isNotEmpty)
            FacilityEvidencePhotoStrip(
              imageUrls: l.returnImageUrls,
              label: AppHelper.translate('facility_return_photos'),
              lightboxTitle:
                  '${l.returnCode.isNotEmpty ? l.returnCode : l.loanCode} • ${l.assetName}',
              lightboxSubtitle: '${l.borrowerName} • $rDate',
              accentColor: _emeraldAccent,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildSmallChipAction(
                context,
                icon: Remix.qr_code_line,
                label: AppHelper.translate('facility_loan_qr_btn'),
                color: _violetAccent,
                onTap: () => _showLoanQrReceiptDialog(context, l),
              ),
              _buildSmallChipAction(
                context,
                icon: Remix.printer_line,
                label: AppHelper.translate('facility_print_handover_pdf'),
                color: _tealAccent,
                onTap: () => controller.printLoanQrReceiptPdf(context, l),
              ),
              if (!isReturned)
                _buildSmallChipAction(
                  context,
                  icon: Remix.checkbox_circle_line,
                  label: AppHelper.translate('facility_return_btn'),
                  color: _emeraldAccent,
                  onTap: () => _showReturnLoanDialog(context, l),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 3: RIWAYAT LOG AKTIVITAS
  // ===========================================================================
  Widget _buildLogsTab(BuildContext context) {
    final logsList = controller.filteredLogs;
    final filterOpts = [
      (key: 'all', label: AppHelper.translate('all')),
      (key: 'receive', label: controller.actionTypeLabel('receive')),
      (key: 'move', label: controller.actionTypeLabel('move')),
      (key: 'borrow', label: controller.actionTypeLabel('borrow')),
      (key: 'return', label: controller.actionTypeLabel('return')),
      (key: 'maintenance', label: controller.actionTypeLabel('maintenance')),
      (key: 'service_done', label: controller.actionTypeLabel('service_done')),
      (key: 'opname', label: controller.actionTypeLabel('opname')),
      (key: 'dispose', label: controller.actionTypeLabel('dispose')),
      (key: 'damage', label: controller.actionTypeLabel('damage')),
      (key: 'found', label: controller.actionTypeLabel('found')),
      (key: 'revert', label: controller.actionTypeLabel('revert')),
      (key: 'create', label: controller.actionTypeLabel('create')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              for (int i = 0; i < filterOpts.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                _buildSelectablePill(
                  context,
                  label: filterOpts[i].label,
                  selected:
                      controller.logActionFilter.value == filterOpts[i].key,
                  onTap: () {
                    controller.logActionFilter.value = filterOpts[i].key;
                    controller.applyLogFilters();
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (logsList.isEmpty)
          _buildEmptyStateCard(
            context,
            icon: Remix.history_line,
            text: AppHelper.translate('facility_empty_logs'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: logsList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 7),
            itemBuilder: (context, idx) {
              final lg = logsList[idx];
              final dt = lg.timestampMs > 0
                  ? DateFormat('dd MMM yyyy • HH:mm').format(
                      DateTime.fromMillisecondsSinceEpoch(lg.timestampMs),
                    )
                  : '-';
              return Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppTheme.borderColor(context),
                    width: 0.85,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _buildBadge(
                          controller.actionTypeLabel(lg.actionType),
                          _logActionColor(lg.actionType),
                        ),
                        const SizedBox(width: 5),
                        _buildBadge(lg.assetCode, _slateAccent),
                        if (lg.referenceCode.isNotEmpty) ...[
                          const SizedBox(width: 5),
                          _buildBadge(lg.referenceCode, _tealAccent),
                        ],
                        const Spacer(),
                        Text(
                          dt,
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      lg.assetName,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    if (lg.fromLocation.isNotEmpty ||
                        lg.toLocation.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${lg.fromLocation.isNotEmpty ? lg.fromLocation : "-"}  →  ${lg.toLocation.isNotEmpty ? lg.toLocation : "-"}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _blueAccent,
                        ),
                      ),
                    ],
                    if (lg.notes.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        lg.notes,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                    if (lg.evidenceImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: lg.evidenceImageUrls,
                        label: AppHelper.translate('facility_evidence_photos'),
                        lightboxTitle:
                            '${controller.actionTypeLabel(lg.actionType)} • ${lg.assetName}',
                        lightboxSubtitle:
                            '${lg.assetCode} • $dt • ${lg.actorName}',
                        accentColor: _logActionColor(lg.actionType),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lg.isReverted
                                ? '${AppHelper.translate('recorded_by')}: ${lg.actorName} • ${AppHelper.translate('facility_reverted_badge')}${lg.revertedByName.isNotEmpty ? " (${lg.revertedByName})" : ""}'
                                : '${AppHelper.translate('recorded_by')}: ${lg.actorName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.textSub(context),
                            ),
                          ),
                        ),
                        if (lg.isReverted)
                          _buildBadge(
                            AppHelper.translate('facility_reverted_badge'),
                            _slateAccent,
                          )
                        else if (lg.canRevert)
                          _buildSmallChipAction(
                            context,
                            icon: Remix.arrow_go_back_line,
                            label: AppHelper.translate('facility_undo_btn'),
                            color: _roseAccent,
                            onTap: () => _confirmRevertLog(context, lg),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ===========================================================================
  // TAB 5: LAPORAN & ANALITIK SARPRAS (GRAFIK INTERAKTIF + FILTER BULANAN)
  // ===========================================================================
  Widget _buildReportsTab(BuildContext context, {required bool isDesktop}) {
    final total = controller.kpiTotalAssets.value;
    final bool allTime = controller.reportAllTime.value;
    final String monthLabel = DateFormat('MMMM yyyy')
        .format(controller.reportSelectedMonth.value);

    final int bUnits = controller.reportBorrowedUnits.value;
    final int rUnits = controller.reportReturnedUnits.value;
    final String returnRate = bUnits > 0
        ? '${((rUnits / bUnits) * 100).clamp(0, 100).toStringAsFixed(0)}%'
        : '0%';

    final condItems = [
      (
        label: AppHelper.translate('facility_cond_good'),
        count: controller.kpiGoodCount.value,
        color: _emeraldAccent,
      ),
      (
        label: AppHelper.translate('facility_cond_minor'),
        count: controller.kpiMinorDamageCount.value,
        color: _amberAccent,
      ),
      (
        label: AppHelper.translate('facility_cond_heavy'),
        count: controller.kpiHeavyDamageCount.value,
        color: _roseAccent,
      ),
      (
        label: AppHelper.translate('facility_cond_lost'),
        count: controller.kpiLostCount.value,
        color: _slateAccent,
      ),
    ];

    // 1. Period Filter + Export Toolbar
    final toolbarCard = Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Monthly Switcher (◀ November 2026 ▶)
              Container(
                height: 32,
                decoration: BoxDecoration(
                  color: !allTime
                      ? _blueAccent.withOpacity(0.08)
                      : AppTheme.subtleBg(context),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: !allTime
                        ? _blueAccent.withOpacity(0.35)
                        : AppTheme.borderColor(context),
                    width: 0.85,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 30,
                      ),
                      icon: Icon(
                        Remix.arrow_left_s_line,
                        size: 16,
                        color: !allTime
                            ? _blueAccent
                            : AppTheme.textSub(context),
                      ),
                      onPressed: controller.previousReportMonth,
                    ),
                    InkWell(
                      onTap: () => controller.setReportAllTime(false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.calendar_2_line,
                              size: 13,
                              color: !allTime
                                  ? _blueAccent
                                  : AppTheme.textSub(context),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              monthLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: !allTime
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: !allTime
                                    ? _blueAccent
                                    : AppTheme.textMain(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 30,
                      ),
                      icon: Icon(
                        Remix.arrow_right_s_line,
                        size: 16,
                        color: !allTime
                            ? _blueAccent
                            : AppTheme.textSub(context),
                      ),
                      onPressed: controller.nextReportMonth,
                    ),
                  ],
                ),
              ),
              _buildSelectablePill(
                context,
                label: AppHelper.translate('facility_report_6m_all'),
                selected: allTime,
                onTap: () => controller.setReportAllTime(!allTime),
              ),
              SizedBox(
                height: 30,
                child: _buildFilterSheetPill(
                  context,
                  icon: Remix.calendar_event_line,
                  label: controller.reportSemesterFilter.value == 'all'
                      ? AppHelper.translate('facility_all_semesters')
                      : controller.formatSemesterKeyLabel(
                          controller.reportSemesterFilter.value,
                          shortLabel: true,
                        ),
                  isActive: controller.reportSemesterFilter.value != 'all',
                  onTap: () => _showFilterPickerSheet(
                    context,
                    title: AppHelper.translate(
                      'facility_filter_semester_title',
                    ),
                    currentValue: controller.reportSemesterFilter.value,
                    options: [
                      (
                        value: 'all',
                        label: AppHelper.translate('facility_all_semesters'),
                      ),
                      ...controller.availableSemesterKeys.map(
                        (sk) => (
                          value: sk,
                          label: controller.formatSemesterKeyLabel(sk),
                        ),
                      ),
                    ],
                    onSelected: (v) =>
                        controller.reportSemesterFilter.value = v,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.archive_drawer_line,
                  label: controller.isExportingPdf.value
                      ? 'PDF...'
                      : AppHelper.translate('facility_print_semester_pdf'),
                  accent: _tealAccent,
                  onTap: controller.isExportingPdf.value
                      ? null
                      : () => controller.printSemesterReceiptReportPdf(
                          context,
                          semesterKey: controller.reportSemesterFilter.value,
                        ),
                ),
              ),
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.ri_file_pdf_2_line,
                  label: controller.isExportingPdf.value
                      ? 'PDF...'
                      : AppHelper.translate('facility_export_pdf'),
                  accent: _roseAccent,
                  onTap: controller.isExportingPdf.value
                      ? null
                      : () => controller.exportReportPdf(
                          context,
                          onlyFiltered: false,
                        ),
                ),
              ),
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.building_2_line,
                  label: controller.isExportingPdf.value
                      ? 'PDF...'
                      : AppHelper.translate('facility_print_kir_pdf'),
                  accent: _tealAccent,
                  onTap: controller.isExportingPdf.value
                      ? null
                      : () => controller.printRoomInventoryPdf(context),
                ),
              ),
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.file_excel_2_line,
                  label: controller.isExportingExcel.value
                      ? 'Excel...'
                      : AppHelper.translate('facility_export_excel'),
                  accent: _emeraldAccent,
                  onTap: controller.isExportingExcel.value
                      ? null
                      : () => controller.exportReportExcel(context),
                ),
              ),
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.printer_line,
                  label: controller.isPrintingLabels.value
                      ? 'PDF...'
                      : AppHelper.translate('facility_print_all_qr_labels'),
                  accent: _violetAccent,
                  onTap: controller.isPrintingLabels.value
                      ? null
                      : () => controller.printAssetQrLabelsPdf(
                          context,
                          controller.assets
                              .where((a) => a.status != 'disposed')
                              .toList(),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    // 2. Period Loan & Return Mini KPI Cards
    final periodMetrics = [
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_report_borrowed_units'),
        value: '$bUnits',
        subtitle:
            '${controller.reportBorrowedTxCount.value} ${AppHelper.translate("facility_report_transactions")}',
        icon: Remix.hand_coin_line,
        accent: _blueAccent,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_report_returned_units'),
        value: '$rUnits',
        subtitle:
            '$returnRate • ${controller.reportReturnedTxCount.value} ${AppHelper.translate("facility_report_transactions")}',
        icon: Remix.checkbox_circle_line,
        accent: _emeraldAccent,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_report_active_overdue'),
        value: '${controller.reportActiveLoanUnits.value}',
        subtitle:
            '${controller.reportOverdueUnits.value} ${AppHelper.translate("facility_overdue")}',
        icon: Remix.time_line,
        accent: controller.reportOverdueUnits.value > 0
            ? _roseAccent
            : _amberAccent,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('facility_report_transfers_period'),
        value: '${controller.reportTransfersInPeriod.value}',
        subtitle: allTime
            ? AppHelper.translate('facility_report_6m_all')
            : monthLabel,
        icon: Remix.arrow_left_right_line,
        accent: _violetAccent,
      ),
    ];

    // 3. Catchy Grouped Bar Chart: Borrowed vs Returned
    final series = controller.reportLoanChartSeries;
    double maxY = 5.0;
    for (final pt in series) {
      if (pt.borrowedUnits > maxY) maxY = pt.borrowedUnits.toDouble();
      if (pt.returnedUnits > maxY) maxY = pt.returnedUnits.toDouble();
    }
    maxY = ((maxY * 1.25).ceilToDouble()).clamp(4.0, 999999.0);

    final loanChartCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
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
                      AppHelper.translate('facility_report_loan_chart_title'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    Text(
                      allTime
                          ? AppHelper.translate('facility_report_last_6_months')
                          : '${AppHelper.translate("facility_report_weekly_breakdown")} • $monthLabel',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildLegendDot(
                    context,
                    AppHelper.translate('facility_status_borrowed'),
                    _blueAccent,
                  ),
                  const SizedBox(width: 10),
                  _buildLegendDot(
                    context,
                    AppHelper.translate('facility_loan_returned'),
                    _emeraldAccent,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 195,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: (maxY / 4).ceilToDouble().clamp(1, 99999),
                  getDrawingHorizontalLine: (v) => FlLine(
                    color: AppTheme.borderColor(context).withOpacity(0.6),
                    strokeWidth: 0.8,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: (maxY / 4).ceilToDouble().clamp(1, 99999),
                      getTitlesWidget: (val, _) => Text(
                        val.toInt().toString(),
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (val, _) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= series.length)
                          return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            series[idx].label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textSub(context),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    tooltipMargin: 6,
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final pt = series[group.x.toInt()];
                      final lbl = rodIndex == 0
                          ? AppHelper.translate('facility_status_borrowed')
                          : AppHelper.translate('facility_loan_returned');
                      return BarTooltipItem(
                        '${pt.label}\n$lbl: ${rod.toY.toInt()} ${AppHelper.translate("facility_unit_short")}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (int i = 0; i < series.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: series[i].borrowedUnits.toDouble(),
                          width: isDesktop ? 16 : 12,
                          color: _blueAccent,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                        BarChartRodData(
                          toY: series[i].returnedUnits.toDouble(),
                          width: isDesktop ? 16 : 12,
                          color: _emeraldAccent,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    // 4. Catchy Donut Chart: Asset Condition Distribution
    final int condTotal = condItems.fold(0, (a, b) => a + b.count);
    final String goodPct = condTotal > 0
        ? '${((controller.kpiGoodCount.value / condTotal) * 100).toStringAsFixed(0)}%'
        : '0%';

    final condDonutCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('facility_condition_distribution'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMain(context),
            ),
          ),
          Text(
            '$total ${AppHelper.translate("facility_unit_short")} • ${controller.formatRupiah(controller.kpiTotalAssetValue.value)}',
            style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 132,
                height: 132,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 42,
                        sections: condTotal == 0
                            ? [
                                PieChartSectionData(
                                  value: 1,
                                  color: AppTheme.subtleBg(context),
                                  radius: 18,
                                  showTitle: false,
                                ),
                              ]
                            : [
                                for (final item in condItems)
                                  if (item.count > 0)
                                    PieChartSectionData(
                                      value: item.count.toDouble(),
                                      color: item.color,
                                      radius: 18,
                                      showTitle: false,
                                    ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          goodPct,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                        Text(
                          AppHelper.translate('facility_cond_good'),
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in condItems) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.color,
                                borderRadius: BorderRadius.circular(2.5),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMain(context),
                                ),
                              ),
                            ),
                            Text(
                              '${item.count} (${condTotal > 0 ? ((item.count / condTotal) * 100).toStringAsFixed(0) : "0"}%)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMain(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    // 5. Top 5 Most Borrowed Items Card
    final topBorrowed = controller.reportTopBorrowedAssets;
    final int maxTopUnits = topBorrowed.isNotEmpty
        ? topBorrowed.first.totalUnits
        : 1;
    final topBorrowedCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('facility_report_top_borrowed'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMain(context),
            ),
          ),
          const SizedBox(height: 12),
          if (topBorrowed.isEmpty)
            Text(
              AppHelper.translate('facility_empty_loans'),
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSub(context),
              ),
            )
          else
            for (int i = 0; i < topBorrowed.length; i++) ...[
              _buildStatBar(
                context,
                label:
                    '${i + 1}. ${topBorrowed[i].assetName} (${topBorrowed[i].assetCode}) • ${topBorrowed[i].borrowCount}x',
                count: topBorrowed[i].totalUnits,
                total: maxTopUnits,
                color: _violetAccent,
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );

    // 6. Category Recap Card
    final catCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('facility_category_recap'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMain(context),
            ),
          ),
          const SizedBox(height: 12),
          if (controller.categorySummaries.isEmpty)
            Text(
              AppHelper.translate('facility_empty_assets'),
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSub(context),
              ),
            )
          else
            for (final cs in controller.categorySummaries) ...[
              _buildStatBar(
                context,
                label:
                    '${cs.categoryName} (${controller.formatRupiah(cs.totalValue)})',
                count: cs.count,
                total: total,
                color: _blueAccent,
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );

    final semSums = controller.semesterReceiptSummaries;
    final int maxSemUnits = semSums.isNotEmpty
        ? semSums.map((e) => e.totalUnits).reduce((a, b) => a > b ? a : b)
        : 1;
    final semesterRecapCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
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
                      AppHelper.translate('facility_semester_receipt_recap'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    Text(
                      '${AppHelper.translate("facility_report_service_cost")}: ${controller.formatRupiah(controller.kpiTotalMaintenanceCost.value)} • ${AppHelper.translate("facility_tab_disposals")}: ${controller.kpiTotalDisposedUnits.value} ${AppHelper.translate("facility_unit_short")} (${controller.formatRupiah(controller.kpiTotalDisposedValue.value)})',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                  ],
                ),
              ),
              _buildSmallChipAction(
                context,
                icon: Remix.printer_line,
                label: AppHelper.translate('facility_print_semester_pdf'),
                color: _tealAccent,
                onTap: () => controller.printSemesterReceiptReportPdf(
                  context,
                  semesterKey: controller.reportSemesterFilter.value,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (semSums.isEmpty)
            Text(
              AppHelper.translate('facility_empty_receipts'),
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSub(context),
              ),
            )
          else
            for (final ss in semSums) ...[
              _buildStatBar(
                context,
                label:
                    '${controller.formatSemesterLabel(ss.academicYear, ss.semester, shortLabel: true)} • ${ss.txCount} ${AppHelper.translate("facility_receipt_tx_short")} (${controller.formatRupiah(ss.totalValue)})',
                count: ss.totalUnits,
                total: maxSemUnits,
                color: _tealAccent,
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        toolbarCard,
        const SizedBox(height: 10),
        if (isDesktop)
          Row(
            children: [
              for (int i = 0; i < periodMetrics.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: periodMetrics[i]),
              ],
            ],
          )
        else
          Column(
            children: [
              Row(
                children: [
                  Expanded(child: periodMetrics[0]),
                  const SizedBox(width: 8),
                  Expanded(child: periodMetrics[1]),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: periodMetrics[2]),
                  const SizedBox(width: 8),
                  Expanded(child: periodMetrics[3]),
                ],
              ),
            ],
          ),
        const SizedBox(height: 12),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: loanChartCard),
              const SizedBox(width: 12),
              Expanded(flex: 4, child: condDonutCard),
            ],
          )
        else
          Column(
            children: [
              loanChartCard,
              const SizedBox(height: 10),
              condDonutCard,
            ],
          ),
        const SizedBox(height: 12),
        semesterRecapCard,
        const SizedBox(height: 12),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: topBorrowedCard),
              const SizedBox(width: 12),
              Expanded(child: catCard),
            ],
          )
        else
          Column(
            children: [topBorrowedCard, const SizedBox(height: 10), catCard],
          ),
      ],
    );
  }

  Widget _buildLegendDot(BuildContext context, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2.5),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
        ),
      ],
    );
  }

  Widget _buildStatBar(
    BuildContext context, {
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final ratio = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    final pct = total > 0 ? '${(ratio * 100).toStringAsFixed(0)}%' : '0%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMain(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count ($pct)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMain(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5.5,
            backgroundColor: AppTheme.subtleBg(context),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // QR SCANNER MODAL (REFERENSI BARCODE_ATTENDANCE: KAMERA + USB/MANUAL)
  // ===========================================================================
  void _handleQrCode(BuildContext context, String raw, {required String mode}) {
    final clean = raw.trim();
    if (clean.isEmpty) return;

    // 1. Cek terlebih dahulu apakah QR yang discan adalah KODE PEMINJAMAN (LOAN-...)
    final matchedLoan = controller.findActiveLoanByCode(clean);
    if (matchedLoan != null) {
      _loanScanTX.clear();
      _loanQueryVN.value = '';
      _returnScanTX.clear();
      _returnQueryVN.value = '';
      _showReturnLoanDialog(context, matchedLoan);
      return;
    }

    // 1B. Cek apakah QR yang discan adalah KODE PENERIMAAN BAST (RCV-...)
    final matchedReceipt = controller.findReceiptByCode(clean);
    if (matchedReceipt != null) {
      final rAsset = controller.assets.firstWhereOrNull(
        (a) => a.id == matchedReceipt.assetId,
      );
      if (rAsset != null) {
        _openAssetDetailModal(context, rAsset);
        return;
      }
    }

    // 2. Cek kode inventaris / kode barang / nomor seri barang
    final asset = controller.findAssetByScannedCode(clean);
    if (asset == null) {
      AppSnackbar.error(
        context,
        '${AppHelper.translate('facility_asset_not_found')}: $clean',
      );
      return;
    }
    _transferScanTX.clear();
    _transferQueryVN.value = '';
    _loanScanTX.clear();
    _loanQueryVN.value = '';
    _returnScanTX.clear();
    _returnQueryVN.value = '';

    if (mode == 'transfer') {
      _showTransferAssetDialog(context, asset);
      return;
    }
    if (mode == 'return') {
      final activeLoan = controller.loans.firstWhereOrNull(
        (l) => l.assetId == asset.id && l.status == 'borrowed',
      );
      if (activeLoan != null) {
        _showReturnLoanDialog(context, activeLoan);
      } else {
        AppSnackbar.error(
          context,
          AppHelper.translate('facility_no_active_loan_for_asset'),
        );
      }
      return;
    }
    if (mode == 'loan') {
      if (asset.availableQty > 0) {
        _showBorrowAssetDialog(context, asset);
      } else {
        final activeLoan = controller.loans.firstWhereOrNull(
          (l) => l.assetId == asset.id && l.status == 'borrowed',
        );
        if (activeLoan != null) {
          _showReturnLoanDialog(context, activeLoan);
        } else {
          AppSnackbar.error(
            context,
            AppHelper.translate('facility_out_of_stock'),
          );
        }
      }
      return;
    }

    _showScannedAssetActionSheet(context, asset);
  }

  void _showScannedAssetActionSheet(
    BuildContext context,
    FacilityAssetModel asset,
  ) {
    final activeLoan = asset.status == 'borrowed'
        ? controller.loans.firstWhereOrNull(
            (l) => l.assetId == asset.id && l.status == 'borrowed',
          )
        : null;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          asset.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildBadge(asset.assetCode, _blueAccent),
                _buildBadge(
                  controller.statusLabel(asset.status),
                  _statusColor(asset.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${AppHelper.translate("facility_location")}: ${asset.locationName}',
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(ctx)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildCompactBtn(
                  ctx,
                  icon: Remix.arrow_left_right_line,
                  label: AppHelper.translate('facility_transfer_btn'),
                  accent: _blueAccent,
                  onTap: () {
                    Navigator.pop(ctx);
                    _showTransferAssetDialog(context, asset);
                  },
                ),
                if (activeLoan != null)
                  _buildCompactBtn(
                    ctx,
                    icon: Remix.checkbox_circle_line,
                    label: AppHelper.translate('facility_return_btn'),
                    accent: _emeraldAccent,
                    onTap: () {
                      Navigator.pop(ctx);
                      _showReturnLoanDialog(context, activeLoan);
                    },
                  )
                else if (asset.status == 'available')
                  _buildCompactBtn(
                    ctx,
                    icon: Remix.hand_coin_line,
                    label: AppHelper.translate('facility_borrow_btn'),
                    accent: _emeraldAccent,
                    onTap: () {
                      Navigator.pop(ctx);
                      _showBorrowAssetDialog(context, asset);
                    },
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('close'),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showQrScannerModal(BuildContext context, {required String mode}) {
    showDialog(
      context: context,
      builder: (ctx) => _FacilityQrScannerDialog(
        title: mode == 'transfer'
            ? AppHelper.translate('facility_transfer_scan_title')
            : (mode == 'return'
                  ? AppHelper.translate('facility_return_desk_title')
                  : (mode == 'loan'
                        ? AppHelper.translate('facility_borrow_desk_title')
                        : AppHelper.translate('facility_scan_qr'))),
        onCodeDetected: (code) {
          Navigator.pop(ctx);
          _handleQrCode(context, code, mode: mode);
        },
      ),
    );
  }

  /// Menu Cetak & Ekspor Modern SARPRAS (Daftar Barang Modern, KIR per Ruangan, Stiker QR, & Excel)
  void _showModernPrintMenuSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _tealAccent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Remix.printer_line,
                      size: 17,
                      color: _tealAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('facility_print_menu_title'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMain(ctx),
                          ),
                        ),
                        Text(
                          AppHelper.translate('facility_print_menu_sub'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSub(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.file_list_3_line,
                        accent: _blueAccent,
                        title: AppHelper.translate(
                          'facility_print_modern_list',
                        ),
                        subtitle:
                            '${controller.filteredAssets.length} ${AppHelper.translate("facility_items_unit")} • ${AppHelper.translate("facility_print_modern_list_sub")}',
                        onTap: () {
                          Navigator.pop(ctx);
                          controller.exportReportPdf(
                            context,
                            onlyFiltered: true,
                          );
                        },
                      ),
                      const SizedBox(height: 7),
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.archive_drawer_line,
                        accent: _tealAccent,
                        title: AppHelper.translate(
                          'facility_print_semester_pdf',
                        ),
                        subtitle:
                            '${controller.kpiActiveReceiptsCount.value} ${AppHelper.translate("facility_receipt_tx_short")} • ${AppHelper.translate("facility_print_semester_pdf_sub")}',
                        onTap: () {
                          Navigator.pop(ctx);
                          controller.printSemesterReceiptReportPdf(
                            context,
                            semesterKey:
                                controller.selectedSemesterFilter.value,
                          );
                        },
                      ),
                      const SizedBox(height: 7),
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.building_2_line,
                        accent: _tealAccent,
                        title: AppHelper.translate('facility_print_kir_pdf'),
                        subtitle:
                            '${controller.uniqueLocations.length} ${AppHelper.translate("facility_rooms_unit")} • ${AppHelper.translate("facility_print_kir_pdf_sub")}',
                        onTap: () {
                          Navigator.pop(ctx);
                          controller.printRoomInventoryPdf(
                            context,
                            specificRoom:
                                controller.selectedLocationFilter.value != 'all'
                                ? controller.selectedLocationFilter.value
                                : null,
                          );
                        },
                      ),
                      const SizedBox(height: 7),
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.qr_code_line,
                        accent: _violetAccent,
                        title: AppHelper.translate('facility_print_qr_labels'),
                        subtitle:
                            '${controller.filteredAssets.length} ${AppHelper.translate("facility_items_unit")} • ${AppHelper.translate("facility_print_qr_labels_sub")}',
                        onTap: () {
                          Navigator.pop(ctx);
                          controller.printAssetQrLabelsPdf(
                            context,
                            controller.filteredAssets.toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 7),
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.file_excel_2_line,
                        accent: _emeraldAccent,
                        title: AppHelper.translate('facility_export_excel'),
                        subtitle: AppHelper.translate(
                          'facility_export_excel_sub',
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          controller.exportReportExcel(context);
                        },
                      ),
                      const SizedBox(height: 7),
                      _buildPrintOptionTile(
                        ctx,
                        icon: Remix.file_excel_2_line,
                        accent: _blueAccent,
                        title: AppHelper.translate(
                          'facility_bulk_import_title',
                        ),
                        subtitle: AppHelper.translate(
                          'facility_bulk_import_sub',
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          FacilityBulkImportDialog.show(
                            context: context,
                            controller: controller,
                          );
                        },
                      ),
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

  Widget _buildPrintOptionTile(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMain(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.textSub(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Remix.arrow_right_s_line,
              size: 16,
              color: AppTheme.textSub(context),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // QR LABEL PREVIEW & PRINT MODAL
  // ===========================================================================
  void _showQrPreviewDialog(BuildContext context, FacilityAssetModel a) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Container(
          width: 330,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate('facility_qr_label'),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMain(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: _QrCodeWidget(code: a.assetCode),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            a.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.assetCode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            controller
                                    .settingController
                                    .schoolSetting
                                    .value
                                    ?.name ??
                                'SkulHub',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate('close'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactBtn(
                    ctx,
                    icon: Remix.printer_line,
                    label: AppHelper.translate('facility_print_qr_sticker_pdf'),
                    filledColor: _blueAccent,
                    onTap: () {
                      Navigator.pop(ctx);
                      controller.printAssetQrLabelsPdf(context, [a]);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // MODAL PERPINDAHAN BARANG (FAKULTAS A -> FAKULTAS B)
  // ===========================================================================
  void _showTransferAssetDialog(
    BuildContext context,
    FacilityAssetModel asset,
  ) {
    final destTX = TextEditingController();
    final qtyTX = TextEditingController(
      text: '${asset.availableQty > 0 ? asset.availableQty : asset.quantity}',
    );
    final picTX = TextEditingController();
    final notesTX = TextEditingController();
    final condVN = ValueNotifier<String>(asset.condition);
    final statusVN = ValueNotifier<String>(
      asset.status == 'borrowed' ? 'available' : asset.status,
    );
    final existingPhotosVN = ValueNotifier<List<String>>([]);
    final pickedPhotosVN = ValueNotifier<List<XFile>>([]);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('facility_transfer_title'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              '${asset.assetCode} • ${asset.name}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSub(ctx),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.subtleBg(ctx),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.borderColor(ctx),
                      width: 0.85,
                    ),
                  ),
                  child: Text(
                    '${AppHelper.translate("facility_from_location")}: ${asset.locationName.isNotEmpty ? asset.locationName : "-"} • ${AppHelper.translate("facility_status_available")}: ${asset.availableQty}/${asset.quantity}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textMain(ctx),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyTX,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textMain(ctx),
                  ),
                  decoration: _fieldDeco(
                    ctx,
                    '${AppHelper.translate("facility_transfer_qty")} (Max ${asset.availableQty} / Total ${asset.quantity}) *',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate('facility_transfer_partial_hint'),
                  style: TextStyle(
                    fontSize: 10.3,
                    color: AppTheme.textSub(ctx),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: destTX,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textMain(ctx),
                  ),
                  decoration: _fieldDeco(
                    ctx,
                    '${AppHelper.translate("facility_to_location")} *',
                  ),
                ),
                if (controller.uniqueLocations.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: controller.uniqueLocations
                        .where((loc) => loc != asset.locationName)
                        .take(6)
                        .map(
                          (loc) => InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => destTX.text = loc,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _blueAccent.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                loc,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: _blueAccent,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: picTX,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textMain(ctx),
                  ),
                  decoration: _fieldDeco(
                    ctx,
                    AppHelper.translate('facility_pic_label'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ValueListenableBuilder<String>(
                        valueListenable: condVN,
                        builder: (_, val, __) =>
                            DropdownButtonFormField<String>(
                              value: val,
                              isDense: true,
                              style: TextStyle(
                                fontSize: 11.8,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_condition'),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'good',
                                  child: Text(
                                    AppHelper.translate('facility_cond_good'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'minor_damage',
                                  child: Text(
                                    AppHelper.translate('facility_cond_minor'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'heavy_damage',
                                  child: Text(
                                    AppHelper.translate('facility_cond_heavy'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'lost',
                                  child: Text(
                                    AppHelper.translate('facility_cond_lost'),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) condVN.value = v;
                              },
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ValueListenableBuilder<String>(
                        valueListenable: statusVN,
                        builder: (_, val, __) =>
                            DropdownButtonFormField<String>(
                              value: val,
                              isDense: true,
                              style: TextStyle(
                                fontSize: 11.8,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('status'),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'available',
                                  child: Text(
                                    AppHelper.translate(
                                      'facility_status_available',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'maintenance',
                                  child: Text(
                                    AppHelper.translate(
                                      'facility_status_maintenance',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'disposed',
                                  child: Text(
                                    AppHelper.translate(
                                      'facility_status_disposed',
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) statusVN.value = v;
                              },
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesTX,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textMain(ctx),
                  ),
                  decoration: _fieldDeco(
                    ctx,
                    AppHelper.translate('facility_movement_notes'),
                  ),
                ),
                const SizedBox(height: 10),
                FacilityMultiPhotoPicker(
                  existingUrlsVN: existingPhotosVN,
                  pickedFilesVN: pickedPhotosVN,
                  maxPhotos: 5,
                  title: AppHelper.translate('facility_evidence_photos'),
                  subtitle: AppHelper.translate(
                    'facility_evidence_photos_hint',
                  ),
                  accentColor: _blueAccent,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () async {
              final parsedQty = int.tryParse(qtyTX.text.trim()) ?? 0;
              final ok = await controller.transferAssetLocation(
                context: ctx,
                asset: asset,
                destinationLocation: destTX.text,
                newCondition: condVN.value,
                newStatus: statusVN.value,
                transferQty: parsedQty,
                responsiblePerson: picTX.text,
                notes: notesTX.text,
                evidencePhotos: pickedPhotosVN.value,
              );
              if (ok && ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MODAL TAMBAH / EDIT BARANG (COMPACT INPUTS)
  // ===========================================================================
  void _showAssetFormDialog(
    BuildContext context, {
    FacilityAssetModel? existing,
  }) {
    final defaultCat = existing != null
        ? controller.categories.firstWhereOrNull(
            (c) => c.id == existing.categoryId,
          )
        : (controller.categories.isNotEmpty
              ? controller.categories.first
              : null);
    final initDt = existing != null && existing.receivedAtMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(existing.receivedAtMs)
        : DateTime.now();

    final selectedCatVN = ValueNotifier<FacilityCategoryModel?>(defaultCat);
    final fundingVN = ValueNotifier<String>(
      existing?.fundingSource ??
          (controller.fundingSources.isNotEmpty
              ? controller.fundingSources.first.code
              : ''),
    );
    final conditionVN = ValueNotifier<String>(existing?.condition ?? 'good');
    final statusVN = ValueNotifier<String>(existing?.status ?? 'available');
    final receivedDateVN = ValueNotifier<DateTime>(initDt);
    final academicYearVN = ValueNotifier<String>(
      existing != null
          ? existing.effectiveAcademicYear
          : FacilitySemesterHelper.academicYearFromDate(initDt),
    );
    final semesterVN = ValueNotifier<int>(
      existing != null
          ? existing.effectiveSemester
          : FacilitySemesterHelper.semesterFromDate(initDt),
    );
    final unitVN = ValueNotifier<String>(existing?.effectiveUnit ?? 'Unit');

    final codeTX = TextEditingController(
      text:
          existing?.assetCode ??
          controller.generateNextAssetCode(defaultCat?.code ?? 'GEN'),
    );
    final itemCodeTX = TextEditingController(
      text:
          existing?.itemCode ??
          controller.generateNextItemCode(defaultCat?.code ?? 'GEN'),
    );
    final nupTX = TextEditingController(text: existing?.nup ?? '');
    final existingPhotosVN = ValueNotifier<List<String>>(
      existing?.allImageUrls ?? const [],
    );
    final pickedPhotosVN = ValueNotifier<List<XFile>>([]);
    final nameTX = TextEditingController(text: existing?.name ?? '');
    final brandTX = TextEditingController(text: existing?.brandModel ?? '');
    final serialTX = TextEditingController(text: existing?.serialNumber ?? '');
    final locTX = TextEditingController(
      text:
          existing?.locationName ??
          (controller.rooms.isNotEmpty ? controller.rooms.first.name : ''),
    );
    final yearTX = TextEditingController(
      text: '${existing?.acquisitionYear ?? initDt.year}',
    );
    final priceTX = TextEditingController(
      text: existing != null ? '${existing.acquisitionPrice.toInt()}' : '0',
    );
    final qtyTX = TextEditingController(text: '${existing?.quantity ?? 1}');
    final supplierTX = TextEditingController(
      text: existing?.supplierName ?? '',
    );
    final bastTX = TextEditingController(text: existing?.bastNumber ?? '');
    final notesTX = TextEditingController(text: existing?.notes ?? '');

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        existing == null
                            ? AppHelper.translate('facility_add_asset')
                            : AppHelper.translate('facility_edit_asset'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textMain(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Remix.close_line, size: 18),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      FacilityMultiPhotoPicker(
                        existingUrlsVN: existingPhotosVN,
                        pickedFilesVN: pickedPhotosVN,
                        maxPhotos: 5,
                        showPrimaryBadge: true,
                        title: AppHelper.translate('facility_asset_photos'),
                        subtitle: AppHelper.translate(
                          'facility_asset_photos_hint',
                        ),
                        accentColor: _blueAccent,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Obx(() {
                              final cats = controller.categories.toList();
                              return ValueListenableBuilder<
                                FacilityCategoryModel?
                              >(
                                valueListenable: selectedCatVN,
                                builder: (_, selCat, __) {
                                  final matched = selCat != null
                                      ? cats.firstWhereOrNull(
                                          (c) => c.id == selCat.id,
                                        )
                                      : null;
                                  return DropdownButtonFormField<
                                    FacilityCategoryModel?
                                  >(
                                    value: matched,
                                    isExpanded: true,
                                    isDense: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMain(ctx),
                                    ),
                                    decoration: _fieldDeco(
                                      ctx,
                                      AppHelper.translate(
                                        'facility_category_label',
                                      ),
                                    ),
                                    items: [
                                      DropdownMenuItem<FacilityCategoryModel?>(
                                        value: null,
                                        child: Text(
                                          AppHelper.translate(
                                            'facility_uncategorized',
                                          ),
                                          style: TextStyle(
                                            color: AppTheme.textSub(ctx),
                                          ),
                                        ),
                                      ),
                                      ...cats.map(
                                        (c) =>
                                            DropdownMenuItem<
                                              FacilityCategoryModel?
                                            >(
                                              value: c,
                                              child: Text(
                                                '${c.code} - ${c.name}',
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                      ),
                                    ],
                                    onChanged: (c) {
                                      selectedCatVN.value = c;
                                      if (existing == null && c != null) {
                                        codeTX.text = controller
                                            .generateNextAssetCode(c.code);
                                        itemCodeTX.text = controller
                                            .generateNextItemCode(c.code);
                                      }
                                    },
                                  );
                                },
                              );
                            }),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: AppHelper.translate(
                              'facility_add_category',
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () async {
                                final created = await _showCategoryFormDialog(
                                  ctx,
                                );
                                if (created != null) {
                                  selectedCatVN.value = created;
                                }
                              },
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: _blueAccent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: _blueAccent.withOpacity(0.3),
                                    width: 0.85,
                                  ),
                                ),
                                child: const Icon(
                                  Remix.add_line,
                                  size: 16,
                                  color: _blueAccent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: itemCodeTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_item_code_field'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: nupTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_nup_label'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: codeTX,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          '${AppHelper.translate("facility_qr_code_field")} *',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: nameTX,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          '${AppHelper.translate("facility_asset_name")} *',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: brandTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_brand_model'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: serialTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_serial_number'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: locTX,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          '${AppHelper.translate("facility_location")} *',
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FacilityRoomQuickChips(
                          controller: controller,
                          locationCtrl: locTX,
                          onQuickAddRoom: () async {
                            final created = await FacilityRoomFormDialog.show(
                              context: ctx,
                              controller: controller,
                            );
                            if (created != null) locTX.text = created.name;
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      FacilitySemesterSectionPicker(
                        controller: controller,
                        academicYearVN: academicYearVN,
                        semesterVN: semesterVN,
                        dateVN: receivedDateVN,
                        dateLabel: AppHelper.translate(
                          'facility_received_date',
                        ),
                        accentColor: _tealAccent,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: bastTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_bast_number'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: supplierTX,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_supplier_name'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Obx(() {
                                    final sources = controller.fundingSources
                                        .toList();
                                    return ValueListenableBuilder<String>(
                                      valueListenable: fundingVN,
                                      builder: (_, val, __) {
                                        final hasMatch = sources.any(
                                          (s) => s.code == val,
                                        );
                                        final dropdownItems =
                                            <DropdownMenuItem<String>>[
                                              DropdownMenuItem<String>(
                                                value: '',
                                                child: Text(
                                                  AppHelper.translate(
                                                    'facility_funding_none',
                                                  ),
                                                  style: TextStyle(
                                                    color: AppTheme.textSub(
                                                      ctx,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              for (final s in sources)
                                                DropdownMenuItem<String>(
                                                  value: s.code,
                                                  child: Text(
                                                    s.name,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              if (!hasMatch &&
                                                  val.trim().isNotEmpty)
                                                DropdownMenuItem<String>(
                                                  value: val,
                                                  child: Text(
                                                    controller.fundingLabel(
                                                      val,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                            ];
                                        return DropdownButtonFormField<String>(
                                          value:
                                              dropdownItems.any(
                                                (e) => e.value == val,
                                              )
                                              ? val
                                              : '',
                                          isExpanded: true,
                                          isDense: true,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textMain(ctx),
                                          ),
                                          decoration: _fieldDeco(
                                            ctx,
                                            AppHelper.translate(
                                              'facility_funding_source',
                                            ),
                                          ),
                                          items: dropdownItems,
                                          onChanged: (v) {
                                            fundingVN.value = v ?? '';
                                          },
                                        );
                                      },
                                    );
                                  }),
                                ),
                                const SizedBox(width: 5),
                                Tooltip(
                                  message: AppHelper.translate(
                                    'facility_add_funding_source',
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(9),
                                    onTap: () => _showFundingSourceFormDialog(
                                      ctx,
                                      onSaved: (created) =>
                                          fundingVN.value = created.code,
                                    ),
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: _blueAccent.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: _blueAccent.withOpacity(0.3),
                                          width: 0.85,
                                        ),
                                      ),
                                      child: const Icon(
                                        Remix.add_line,
                                        size: 16,
                                        color: _blueAccent,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: yearTX,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_year'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: priceTX,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_price'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: qtyTX,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMain(ctx),
                              ),
                              decoration: _fieldDeco(
                                ctx,
                                AppHelper.translate('facility_received_qty'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: unitVN,
                              builder: (_, u, __) {
                                final units = <String>{
                                  ...FacilitySemesterHelper.standardUnits,
                                  u,
                                }.toList();
                                return DropdownButtonFormField<String>(
                                  value: units.contains(u) ? u : 'Unit',
                                  isDense: true,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                  decoration: _fieldDeco(
                                    ctx,
                                    AppHelper.translate('facility_unit_label'),
                                  ),
                                  items: units
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(e),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) unitVN.value = v;
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: conditionVN,
                              builder: (_, val, __) =>
                                  DropdownButtonFormField<String>(
                                    value: val,
                                    isDense: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMain(ctx),
                                    ),
                                    decoration: _fieldDeco(
                                      ctx,
                                      AppHelper.translate('facility_condition'),
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: 'good',
                                        child: Text(
                                          controller.conditionLabel('good'),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'minor_damage',
                                        child: Text(
                                          controller.conditionLabel(
                                            'minor_damage',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'heavy_damage',
                                        child: Text(
                                          controller.conditionLabel(
                                            'heavy_damage',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'lost',
                                        child: Text(
                                          controller.conditionLabel('lost'),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) conditionVN.value = v;
                                    },
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: statusVN,
                              builder: (_, val, __) =>
                                  DropdownButtonFormField<String>(
                                    value: val,
                                    isDense: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMain(ctx),
                                    ),
                                    decoration: _fieldDeco(
                                      ctx,
                                      AppHelper.translate('status'),
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: 'available',
                                        child: Text(
                                          controller.statusLabel('available'),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'borrowed',
                                        child: Text(
                                          controller.statusLabel('borrowed'),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'maintenance',
                                        child: Text(
                                          controller.statusLabel('maintenance'),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'disposed',
                                        child: Text(
                                          controller.statusLabel('disposed'),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) statusVN.value = v;
                                    },
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: notesTX,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('notes'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate('cancel'),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _buildCompactBtn(
                      ctx,
                      icon: Remix.save_line,
                      label: AppHelper.translate('save'),
                      filledColor: _blueAccent,
                      onTap: () async {
                        if (codeTX.text.trim().isEmpty ||
                            nameTX.text.trim().isEmpty ||
                            locTX.text.trim().isEmpty) {
                          AppSnackbar.error(
                            ctx,
                            AppHelper.translate('fill_required_field'),
                          );
                          return;
                        }
                        final ok = await controller.saveAsset(
                          context: ctx,
                          existing: existing,
                          assetCode: codeTX.text,
                          itemCode: itemCodeTX.text,
                          nup: nupTX.text,
                          name: nameTX.text,
                          brandModel: brandTX.text,
                          serialNumber: serialTX.text,
                          categoryId: selectedCatVN.value?.id ?? '',
                          categoryName:
                              selectedCatVN.value?.name ??
                              AppHelper.translate('facility_uncategorized'),
                          locationName: locTX.text,
                          fundingSource: fundingVN.value,
                          acquisitionYear:
                              int.tryParse(yearTX.text.trim()) ??
                              receivedDateVN.value.year,
                          acquisitionPrice:
                              double.tryParse(priceTX.text.trim()) ?? 0,
                          quantity: int.tryParse(qtyTX.text.trim()) ?? 1,
                          condition: conditionVN.value,
                          status: statusVN.value,
                          notes: notesTX.text,
                          academicYear: academicYearVN.value,
                          acquisitionSemester: semesterVN.value,
                          receivedAtMs:
                              receivedDateVN.value.millisecondsSinceEpoch,
                          unit: unitVN.value,
                          supplierName: supplierTX.text,
                          bastNumber: bastTX.text,
                          existingImageUrls: existingPhotosVN.value,
                          newImageFiles: pickedPhotosVN.value,
                        );
                        if (ok && ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // MODAL PEMINJAMAN, PENGEMBALIAN, & KATEGORI
  // ===========================================================================
  void _showBorrowAssetDialog(BuildContext context, FacilityAssetModel asset) {
    controller.ensureSchoolUsersLoaded();
    final modeVN = ValueNotifier<String>('user');
    final selectedUserVN = ValueNotifier<UserModel?>(null);
    final userSearchVN = ValueNotifier<String>('');
    final dueDateVN = ValueNotifier<DateTime?>(
      DateTime.now().add(const Duration(days: 3)),
    );
    final existingPhotosVN = ValueNotifier<List<String>>([]);
    final pickedPhotosVN = ValueNotifier<List<XFile>>([]);

    final qtyTX = TextEditingController(text: '1');
    final manualNameTX = TextEditingController();
    final manualContactTX = TextEditingController();
    final purposeTX = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('facility_borrow_title'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          Text(
                            '${asset.assetCode} • ${asset.name} (${AppHelper.translate("facility_status_available")}: ${asset.availableQty}/${asset.quantity})',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSub(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Remix.close_line, size: 18),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Jumlah Pinjaman (Qty <= availableQty)
                      TextField(
                        controller: qtyTX,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          '${AppHelper.translate("facility_borrow_qty")} (Max ${asset.availableQty}) *',
                        ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: modeVN,
                        builder: (_, mode, __) => Row(
                          children: [
                            Expanded(
                              child: _buildSelectablePill(
                                ctx,
                                expand: true,
                                label: AppHelper.translate(
                                  'facility_borrower_school_user',
                                ),
                                selected: mode == 'user',
                                onTap: () => modeVN.value = 'user',
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildSelectablePill(
                                ctx,
                                expand: true,
                                label: AppHelper.translate(
                                  'facility_borrower_manual',
                                ),
                                selected: mode == 'manual',
                                onTap: () => modeVN.value = 'manual',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: modeVN,
                        builder: (_, mode, __) {
                          if (mode == 'manual') {
                            return Column(
                              children: [
                                TextField(
                                  controller: manualNameTX,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                  decoration: _fieldDeco(
                                    ctx,
                                    '${AppHelper.translate("facility_borrower_name")} *',
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: manualContactTX,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                  decoration: _fieldDeco(
                                    ctx,
                                    AppHelper.translate(
                                      'facility_borrower_contact',
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          return Obx(() {
                            if (controller.isLoadingUsers.value) {
                              return const Padding(
                                padding: EdgeInsets.all(14),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            }
                            return Column(
                              children: [
                                TextField(
                                  onChanged: (v) => userSearchVN.value = v
                                      .trim()
                                      .toLowerCase(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                  decoration: _fieldDeco(
                                    ctx,
                                    AppHelper.translate(
                                      'facility_search_user_hint',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ValueListenableBuilder<String>(
                                  valueListenable: userSearchVN,
                                  builder: (_, q, __) {
                                    final matches = controller.schoolUsers
                                        .where((u) {
                                          if (q.isEmpty) return true;
                                          return '${u.name ?? ""} ${u.role ?? ""} ${u.regId ?? ""}'
                                              .toLowerCase()
                                              .contains(q);
                                        })
                                        .take(25)
                                        .toList();
                                    return ValueListenableBuilder<UserModel?>(
                                      valueListenable: selectedUserVN,
                                      builder: (_, selUser, __) => Container(
                                        constraints: const BoxConstraints(
                                          maxHeight: 145,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.subtleBg(ctx),
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          border: Border.all(
                                            color: AppTheme.borderColor(ctx),
                                            width: 0.85,
                                          ),
                                        ),
                                        child: ListView.separated(
                                          shrinkWrap: true,
                                          itemCount: matches.length,
                                          separatorBuilder: (_, __) => Divider(
                                            height: 1,
                                            color: AppTheme.borderColor(ctx),
                                          ),
                                          itemBuilder: (_, i) {
                                            final u = matches[i];
                                            final isSel = selUser?.id == u.id;
                                            return ListTile(
                                              dense: true,
                                              visualDensity:
                                                  const VisualDensity(
                                                    vertical: -3,
                                                  ),
                                              selected: isSel,
                                              title: Text(
                                                u.name ?? '-',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              subtitle: Text(
                                                '${(u.role ?? "").toUpperCase()}${u.regId != null && u.regId!.isNotEmpty ? " • ${u.regId}" : ""}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                ),
                                              ),
                                              trailing: isSel
                                                  ? const Icon(
                                                      Remix.check_line,
                                                      size: 15,
                                                      color: _blueAccent,
                                                    )
                                                  : null,
                                              onTap: () =>
                                                  selectedUserVN.value = u,
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: purposeTX,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('facility_borrow_purpose'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: dueDateVN,
                        builder: (_, dt, __) => InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate:
                                  dt ??
                                  DateTime.now().add(const Duration(days: 3)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) dueDateVN.value = picked;
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: AppTheme.borderColor(ctx),
                                width: 0.85,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Remix.calendar_event_line,
                                  size: 14,
                                  color: _blueAccent,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  '${AppHelper.translate("facility_due_date")}: ${dt != null ? DateFormat("dd MMM yyyy").format(dt) : "-"}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FacilityMultiPhotoPicker(
                        existingUrlsVN: existingPhotosVN,
                        pickedFilesVN: pickedPhotosVN,
                        maxPhotos: 5,
                        title: AppHelper.translate('facility_borrow_photos'),
                        subtitle: AppHelper.translate(
                          'facility_evidence_photos_hint',
                        ),
                        accentColor: _emeraldAccent,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate('cancel'),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _buildCompactBtn(
                      ctx,
                      icon: Remix.check_line,
                      label: AppHelper.translate('facility_confirm_borrow'),
                      filledColor: _emeraldAccent,
                      onTap: () async {
                        final int reqQty = int.tryParse(qtyTX.text.trim()) ?? 0;
                        if (reqQty <= 0 || reqQty > asset.availableQty) {
                          AppSnackbar.error(
                            ctx,
                            '${AppHelper.translate("facility_qty_exceeds_available")} (Max ${asset.availableQty})',
                          );
                          return;
                        }
                        final isManual = modeVN.value == 'manual';
                        final u = selectedUserVN.value;
                        final bName = isManual
                            ? manualNameTX.text.trim()
                            : (u?.name ?? '').trim();
                        if (bName.isEmpty) {
                          AppSnackbar.error(
                            ctx,
                            AppHelper.translate('fill_required_field'),
                          );
                          return;
                        }
                        final createdLoan = await controller.borrowAsset(
                          context: ctx,
                          asset: asset,
                          borrowQty: reqQty,
                          borrowerType: modeVN.value,
                          borrowerUserId: isManual ? '' : (u?.id ?? ''),
                          borrowerName: bName,
                          borrowerRole: isManual ? 'manual' : (u?.role ?? ''),
                          borrowerContact: isManual
                              ? manualContactTX.text.trim()
                              : (u?.phone ?? u?.regId ?? ''),
                          purpose: purposeTX.text,
                          dueAtMs: dueDateVN.value?.millisecondsSinceEpoch,
                          evidencePhotos: pickedPhotosVN.value,
                        );
                        if (createdLoan != null && ctx.mounted) {
                          Navigator.pop(ctx);
                          _showLoanQrReceiptDialog(context, createdLoan);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Modal Bukti QR Code Peminjaman (`LOAN-YYYYMMDD-XXXX`) — siap discan saat pengembalian!
  void _showLoanQrReceiptDialog(BuildContext context, FacilityLoanModel loan) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Container(
          width: 330,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate('facility_loan_qr_title'),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMain(ctx),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  children: [
                    Text(
                      loan.loanCode,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF5B8DEF),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${loan.assetName} (${loan.borrowedQty} unit)',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      '${AppHelper.translate("facility_borrower_label")}: ${loan.borrowerName}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (loan.returnCode.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Return: ${loan.returnCode}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: _QrCodeWidget(code: loan.loanCode),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppHelper.translate('facility_scan_loan_qr_hint'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate('close'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactBtn(
                    ctx,
                    icon: Remix.printer_line,
                    label: AppHelper.translate('print_pdf'),
                    filledColor: _violetAccent,
                    onTap: () {
                      Navigator.pop(ctx);
                      controller.printLoanQrReceiptPdf(context, loan);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Modal Pengembalian dengan Rincian Qty Kondisi (Baik / Rusak Ringan / Rusak Berat / Hilang) -> Generate Kode Pengembalian (`RET-...`)
  void _showReturnLoanDialog(BuildContext context, FacilityLoanModel loan) {
    final goodTX = TextEditingController(text: '${loan.borrowedQty}');
    final minorTX = TextEditingController(text: '0');
    final heavyTX = TextEditingController(text: '0');
    final lostTX = TextEditingController(text: '0');
    final notesTX = TextEditingController();
    final existingPhotosVN = ValueNotifier<List<String>>([]);
    final pickedPhotosVN = ValueNotifier<List<XFile>>([]);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppHelper.translate("facility_return_title")} (${loan.loanCode})',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${loan.assetName} • ${loan.borrowedQty} ${AppHelper.translate("facility_unit_short")} • ${loan.borrowerName}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSub(ctx),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 390,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppHelper.translate("facility_return_qty_instruction")} (${loan.borrowedQty} ${AppHelper.translate("facility_unit_short")})',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSub(ctx)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: goodTX,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('facility_cond_good'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: minorTX,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('facility_cond_minor'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: heavyTX,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('facility_cond_heavy'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: lostTX,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMain(ctx),
                        ),
                        decoration: _fieldDeco(
                          ctx,
                          AppHelper.translate('facility_cond_lost'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesTX,
                  maxLines: 2,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('notes')),
                ),
                const SizedBox(height: 10),
                FacilityMultiPhotoPicker(
                  existingUrlsVN: existingPhotosVN,
                  pickedFilesVN: pickedPhotosVN,
                  maxPhotos: 5,
                  title: AppHelper.translate('facility_return_photos'),
                  subtitle: AppHelper.translate(
                    'facility_evidence_photos_hint',
                  ),
                  accentColor: _emeraldAccent,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('facility_confirm_return'),
            filledColor: _emeraldAccent,
            onTap: () async {
              final g = int.tryParse(goodTX.text.trim()) ?? 0;
              final m = int.tryParse(minorTX.text.trim()) ?? 0;
              final h = int.tryParse(heavyTX.text.trim()) ?? 0;
              final l = int.tryParse(lostTX.text.trim()) ?? 0;
              final res = await controller.returnLoan(
                context: ctx,
                loan: loan,
                returnedGoodQty: g,
                returnedMinorDamageQty: m,
                returnedHeavyDamageQty: h,
                returnedLostQty: l,
                returnNotes: notesTX.text,
                evidencePhotos: pickedPhotosVN.value,
              );
              if (res != null && ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  /// Modal Catat Kerusakan / Kehilangan / Perbaikan Per-Unit pada Kode Inventaris Tertentu
  void _showRecordDamageDialog(BuildContext context, FacilityAssetModel asset) {
    final typeVN = ValueNotifier<String>('minor_damage');
    final qtyTX = TextEditingController(text: '1');
    final notesTX = TextEditingController();
    final existingPhotosVN = ValueNotifier<List<String>>([]);
    final pickedPhotosVN = ValueNotifier<List<XFile>>([]);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('facility_damage_title'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              '${asset.assetCode} • ${asset.name}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSub(ctx),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 390,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.subtleBg(ctx),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.borderColor(ctx),
                      width: 0.85,
                    ),
                  ),
                  child: Text(
                    'Total: ${asset.quantity} • ${AppHelper.translate("facility_cond_good")}: ${asset.goodQty} • ${AppHelper.translate("facility_cond_minor")}: ${asset.damagedMinorQty} • ${AppHelper.translate("facility_cond_heavy")}: ${asset.damagedHeavyQty} • ${AppHelper.translate("facility_cond_lost")}: ${asset.lostQty}',
                    style: TextStyle(
                      fontSize: 10.8,
                      color: AppTheme.textMain(ctx),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(
                  valueListenable: typeVN,
                  builder: (_, val, __) => DropdownButtonFormField<String>(
                    value: val,
                    isDense: true,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMain(ctx),
                    ),
                    decoration: _fieldDeco(
                      ctx,
                      AppHelper.translate('facility_damage_type'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'minor_damage',
                        child: Text(AppHelper.translate('facility_cond_minor')),
                      ),
                      DropdownMenuItem(
                        value: 'heavy_damage',
                        child: Text(AppHelper.translate('facility_cond_heavy')),
                      ),
                      DropdownMenuItem(
                        value: 'lost',
                        child: Text(AppHelper.translate('facility_cond_lost')),
                      ),
                      DropdownMenuItem(
                        value: 'maintenance',
                        child: Text(
                          AppHelper.translate('facility_status_maintenance'),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'repaired',
                        child: Text(
                          AppHelper.translate('facility_mark_repaired'),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'found',
                        child: Text(AppHelper.translate('facility_mark_found')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) typeVN.value = v;
                    },
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: qtyTX,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(
                    ctx,
                    '${AppHelper.translate("facility_affected_qty")} *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesTX,
                  maxLines: 2,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(
                    ctx,
                    AppHelper.translate('facility_damage_notes'),
                  ),
                ),
                const SizedBox(height: 10),
                FacilityMultiPhotoPicker(
                  existingUrlsVN: existingPhotosVN,
                  pickedFilesVN: pickedPhotosVN,
                  maxPhotos: 5,
                  title: AppHelper.translate('facility_evidence_photos'),
                  subtitle: AppHelper.translate(
                    'facility_evidence_photos_hint',
                  ),
                  accentColor: _amberAccent,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.save_line,
            label: AppHelper.translate('save'),
            filledColor: _amberAccent,
            onTap: () async {
              final q = int.tryParse(qtyTX.text.trim()) ?? 0;
              final ok = await controller.recordAssetDamage(
                context: ctx,
                asset: asset,
                damageType: typeVN.value,
                affectedQty: q,
                notes: notesTX.text,
                evidencePhotos: pickedPhotosVN.value,
              );
              if (ok && ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Future<FacilityCategoryModel?> _showCategoryFormDialog(
    BuildContext context, {
    FacilityCategoryModel? existing,
  }) async {
    final codeTX = TextEditingController(text: existing?.code ?? '');
    final nameTX = TextEditingController(text: existing?.name ?? '');
    final descTX = TextEditingController(text: existing?.description ?? '');

    final result = await showDialog<FacilityCategoryModel?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          existing == null
              ? AppHelper.translate('facility_add_category')
              : AppHelper.translate('facility_edit_category'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeTX,
                textCapitalization: TextCapitalization.characters,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(
                  ctx,
                  '${AppHelper.translate("facility_category_code")} *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameTX,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(
                  ctx,
                  '${AppHelper.translate("facility_category_name")} *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descTX,
                maxLines: 2,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(ctx, AppHelper.translate('description')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.save_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () async {
              if (codeTX.text.trim().isEmpty || nameTX.text.trim().isEmpty) {
                AppSnackbar.error(
                  ctx,
                  AppHelper.translate('fill_required_field'),
                );
                return;
              }
              final saved = await controller.saveCategory(
                context: ctx,
                existing: existing,
                code: codeTX.text,
                name: nameTX.text,
                description: descTX.text,
              );
              if (saved != null && ctx.mounted) Navigator.pop(ctx, saved);
            },
          ),
        ],
      ),
    );
    codeTX.dispose();
    nameTX.dispose();
    descTX.dispose();
    return result;
  }

  Future<FacilityFundingSourceModel?> _showFundingSourceFormDialog(
    BuildContext context, {
    FacilityFundingSourceModel? existing,
    ValueChanged<FacilityFundingSourceModel>? onSaved,
  }) async {
    final nameTX = TextEditingController(text: existing?.name ?? '');
    final codeTX = TextEditingController(text: existing?.code ?? '');
    final descTX = TextEditingController(text: existing?.description ?? '');

    final result = await showDialog<FacilityFundingSourceModel?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          existing == null
              ? AppHelper.translate('facility_add_funding_source')
              : AppHelper.translate('facility_edit_funding_source'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameTX,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(
                  ctx,
                  '${AppHelper.translate("facility_funding_source_name")} *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeTX,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(
                  ctx,
                  AppHelper.translate('facility_funding_source_code'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descTX,
                maxLines: 2,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(ctx, AppHelper.translate('description')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.save_line,
            label: AppHelper.translate('save'),
            filledColor: _tealAccent,
            onTap: () async {
              if (nameTX.text.trim().isEmpty) {
                AppSnackbar.error(
                  ctx,
                  AppHelper.translate('fill_required_field'),
                );
                return;
              }
              final saved = await controller.saveFundingSource(
                context: ctx,
                existing: existing,
                name: nameTX.text,
                code: codeTX.text,
                description: descTX.text,
              );
              if (saved != null) {
                onSaved?.call(saved);
                if (ctx.mounted) Navigator.pop(ctx, saved);
              }
            },
          ),
        ],
      ),
    );
    nameTX.dispose();
    codeTX.dispose();
    descTX.dispose();
    return result;
  }

  void _confirmDeleteAsset(BuildContext context, FacilityAssetModel a) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          AppHelper.translate('facility_dispose_or_delete_title'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${a.assetCode} • ${a.name}',
              style: const TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppHelper.translate('facility_dispose_or_delete_desc'),
              style: TextStyle(
                fontSize: 11.2,
                color: AppTheme.textSub(ctx),
                height: 1.35,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.delete_bin_6_line,
            label: AppHelper.translate('facility_delete_permanent_btn'),
            accent: _roseAccent,
            onTap: () async {
              Navigator.pop(ctx);
              await controller.deleteAsset(a, context);
            },
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.file_list_3_line,
            label: AppHelper.translate('facility_dispose_official_btn'),
            filledColor: _roseAccent,
            onTap: () {
              Navigator.pop(ctx);
              FacilityDisposalFormDialog.show(
                context: context,
                controller: controller,
                initialAsset: a,
              );
            },
          ),
        ],
      ),
    );
  }

  void _confirmRevertLog(BuildContext context, FacilityMovementLogModel lg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          AppHelper.translate('facility_revert_confirm_title'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${controller.actionTypeLabel(lg.actionType)} • ${lg.assetCode} (${lg.assetName})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMain(ctx),
              ),
            ),
            if (lg.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                lg.notes,
                style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(ctx)),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              AppHelper.translate('facility_revert_confirm_desc'),
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(ctx)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.arrow_go_back_line,
            label: AppHelper.translate('facility_undo_btn'),
            filledColor: _roseAccent,
            onTap: () async {
              Navigator.pop(ctx);
              await controller.revertLogAction(context, lg);
            },
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // COMPACT INPUT & CHIP HELPERS
  // ===========================================================================
  InputDecoration _compactSearchDeco(
    BuildContext context,
    String hint, {
    IconData icon = Remix.search_line,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: AppTheme.textSub(context),
      ),
      prefixIcon: Icon(icon, size: 14.5, color: AppTheme.textSub(context)),
      isDense: true,
      filled: true,
      fillColor: AppTheme.cardBg(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: AppTheme.borderColor(context),
          width: 0.85,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: AppTheme.borderColor(context),
          width: 0.85,
        ),
      ),
    );
  }

  InputDecoration _fieldDeco(BuildContext context, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: AppTheme.textSub(context),
      ),
      isDense: true,
      filled: true,
      fillColor: AppTheme.subtleBg(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: AppTheme.borderColor(context),
          width: 0.85,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: AppTheme.borderColor(context),
          width: 0.85,
        ),
      ),
    );
  }

  Widget _buildFilterSheetPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive
              ? _blueAccent.withOpacity(0.11)
              : AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive
                ? _blueAccent.withOpacity(0.45)
                : AppTheme.borderColor(context),
            width: 0.85,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12.5,
              color: isActive ? _blueAccent : AppTheme.textSub(context),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? _blueAccent : AppTheme.textMain(context),
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              Remix.arrow_down_s_line,
              size: 13.5,
              color: isActive ? _blueAccent : AppTheme.textSub(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterPickerSheet(
    BuildContext context, {
    required String title,
    required String currentValue,
    required List<({String value, String label})> options,
    required ValueChanged<String> onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(ctx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMain(ctx),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: AppTheme.borderColor(ctx)),
                  itemBuilder: (_, i) {
                    final opt = options[i];
                    final selected = opt.value == currentValue;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      title: Text(
                        opt.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: selected
                              ? _blueAccent
                              : AppTheme.textMain(ctx),
                        ),
                      ),
                      trailing: selected
                          ? const Icon(
                              Remix.check_line,
                              size: 16,
                              color: _blueAccent,
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        onSelected(opt.value);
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

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSelectablePill(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool expand = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: expand ? Alignment.center : null,
        decoration: BoxDecoration(
          color: selected
              ? _blueAccent.withOpacity(0.12)
              : AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? _blueAccent.withOpacity(0.45)
                : AppTheme.borderColor(context),
            width: 0.85,
          ),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? _blueAccent : AppTheme.textSub(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallChipAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withOpacity(0.22), width: 0.75),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.subtleBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 30,
            color: AppTheme.textSub(context).withOpacity(0.45),
          ),
          const SizedBox(height: 7),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.8, color: AppTheme.textSub(context)),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'available':
        return _emeraldAccent;
      case 'borrowed':
        return _amberAccent;
      case 'maintenance':
        return _violetAccent;
      default:
        return _slateAccent;
    }
  }

  Color _logActionColor(String a) {
    switch (a) {
      case 'move':
        return _blueAccent;
      case 'borrow':
        return _amberAccent;
      case 'return':
      case 'found':
      case 'service_done':
        return _emeraldAccent;
      case 'revert':
        return _slateAccent;
      case 'condition_change':
      case 'maintenance':
      case 'opname':
        return _violetAccent;
      case 'damage':
      case 'dispose':
        return _roseAccent;
      default:
        return _tealAccent;
    }
  }
}

// =============================================================================
// CAMERA & USB/MANUAL QR SCANNER DIALOG (REFERENSI BARCODE_ATTENDANCE_SCREEN)
// =============================================================================
class _FacilityQrScannerDialog extends StatefulWidget {
  final String title;
  final ValueChanged<String> onCodeDetected;

  const _FacilityQrScannerDialog({
    required this.title,
    required this.onCodeDetected,
  });

  @override
  State<_FacilityQrScannerDialog> createState() =>
      _FacilityQrScannerDialogState();
}

class _FacilityQrScannerDialogState extends State<_FacilityQrScannerDialog> {
  final ValueNotifier<bool> _isCameraModeVN = ValueNotifier<bool>(true);
  late final MobileScannerController _cameraController;
  final TextEditingController _manualTX = TextEditingController();
  final FocusNode _manualFocus = FocusNode();
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _manualTX.dispose();
    _manualFocus.dispose();
    _isCameraModeVN.dispose();
    super.dispose();
  }

  void _emit(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty || _handled) return;
    _handled = true;
    widget.onCodeDetected(clean);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.cardBg(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _isCameraModeVN,
                    builder: (_, isCam, __) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isCam)
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: AppHelper.translate(
                              'facility_switch_camera',
                            ),
                            icon: Icon(
                              Remix.camera_switch_line,
                              size: 17,
                              color: AppTheme.textSub(context),
                            ),
                            onPressed: () => _cameraController.switchCamera(),
                          ),
                        const SizedBox(width: 8),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Remix.close_line,
                            size: 18,
                            color: AppTheme.textSub(context),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Toggle Kamera vs USB / Input Manual (Persis pola barcode_attendance_screen)
              ValueListenableBuilder<bool>(
                valueListenable: _isCameraModeVN,
                builder: (_, isCam, __) => Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _isCameraModeVN.value = true,
                        child: Container(
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCam
                                ? const Color(0xFF5B8DEF)
                                : AppTheme.subtleBg(context),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Remix.camera_lens_line,
                                size: 14,
                                color: isCam
                                    ? Colors.white
                                    : AppTheme.textSub(context),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                AppHelper.translate('facility_camera_scanner'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isCam
                                      ? Colors.white
                                      : AppTheme.textMain(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          _isCameraModeVN.value = false;
                          Future.delayed(
                            const Duration(milliseconds: 120),
                            () => _manualFocus.requestFocus(),
                          );
                        },
                        child: Container(
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: !isCam
                                ? const Color(0xFF5B8DEF)
                                : AppTheme.subtleBg(context),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Remix.qr_scan_2_line,
                                size: 14,
                                color: !isCam
                                    ? Colors.white
                                    : AppTheme.textSub(context),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                AppHelper.translate(
                                  'facility_usb_manual_scanner',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: !isCam
                                      ? Colors.white
                                      : AppTheme.textMain(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<bool>(
                valueListenable: _isCameraModeVN,
                builder: (_, isCam, __) {
                  if (isCam) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 260,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            MobileScanner(
                              controller: _cameraController,
                              onDetect: (capture) {
                                final barcodes = capture.barcodes;
                                if (barcodes.isNotEmpty &&
                                    barcodes.first.rawValue != null) {
                                  _emit(barcodes.first.rawValue!);
                                }
                              },
                            ),
                            Container(
                              width: 175,
                              height: 175,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF23C16B)
                                      .withOpacity(0.85),
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            Positioned(
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.55),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  AppHelper.translate('facility_point_qr_hint'),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      children: [
                        TextField(
                          controller: _manualTX,
                          focusNode: _manualFocus,
                          autofocus: true,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMain(context),
                          ),
                          onSubmitted: _emit,
                          decoration: InputDecoration(
                            hintText: 'INV-ELK-2026-0001',
                            hintStyle: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSub(context),
                            ),
                            prefixIcon: const Icon(
                              Remix.qr_code_line,
                              size: 16,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: AppTheme.subtleBg(context),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(9),
                            onTap: () => _emit(_manualTX.text),
                            child: Container(
                              height: 33,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFF5B8DEF),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                AppHelper.translate('facility_process_scan'),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Widget QR Code Vektor Murni (WebGL-safe: hanya menggunakan drawRect)
class _QrCodeWidget extends StatelessWidget {
  final String code;
  const _QrCodeWidget({required this.code});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _QrCodePainter(FacilityQrEncoder.encode(code)));
  }
}

class _QrCodePainter extends CustomPainter {
  final List<List<bool>> matrix;
  _QrCodePainter(this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    final int n = matrix.length;
    if (n == 0) return;
    final double cell = size.width / n;
    final paint = Paint()..color = const Color(0xFF0F172A);
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter oldDelegate) =>
      oldDelegate.matrix != matrix;
}
