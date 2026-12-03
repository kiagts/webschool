import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/school_facility_controller.dart';
import 'facility_media_widgets.dart';

Color _parseHexColor(String hex, {Color fallback = const Color(0xFF5B8DEF)}) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final parsed = int.tryParse('FF$clean', radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}

Widget _softBadge(String text, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
    decoration: BoxDecoration(
      color: color.withOpacity(0.11),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

List<BoxShadow> _softCardShadow() => [
  BoxShadow(
    color: Colors.black.withOpacity(0.035),
    blurRadius: 12,
    offset: const Offset(0, 3),
  ),
];

Widget _softActionBtn({
  required IconData icon,
  required String label,
  required Color color,
  required VoidCallback onTap,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.5, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _emptyBox(
  BuildContext context, {
  required IconData icon,
  required String message,
  Widget? action,
}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
    decoration: BoxDecoration(
      color: AppTheme.cardBg(context),
      borderRadius: BorderRadius.circular(16),
      boxShadow: _softCardShadow(),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 24, color: AppTheme.textSub(context)),
        ),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: AppTheme.textSub(context)),
        ),
        if (action != null) ...[const SizedBox(height: 12), action],
      ],
    ),
  );
}

/// ============================================================================
/// 1. PANDUAN SETUP AWAL (Muncul otomatis jika Kategori / Sumber Dana masih kosong)
/// Tidak ada data default; pengguna diarahkan membuat Master Data sendiri dengan 1 klik.
/// ============================================================================
class FacilitySetupGuideBanner extends StatelessWidget {
  final SchoolFacilityController controller;
  final VoidCallback onAddCategory;
  final VoidCallback onAddFunding;
  final VoidCallback onAddRoom;

  const FacilitySetupGuideBanner({
    super.key,
    required this.controller,
    required this.onAddCategory,
    required this.onAddFunding,
    required this.onAddRoom,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasCat = controller.categories.isNotEmpty;
      final hasFund = controller.fundingSources.isNotEmpty;
      final hasRoom = controller.rooms.isNotEmpty;
      if (hasCat && hasFund) return const SizedBox.shrink();

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF5B8DEF).withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF5B8DEF).withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Remix.magic_line,
                    size: 16,
                    color: Color(0xFF5B8DEF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('facility_setup_guide_title'),
                        style: TextStyle(
                          fontSize: 13.2,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMain(context),
                        ),
                      ),
                      Text(
                        AppHelper.translate('facility_setup_guide_sub'),
                        style: TextStyle(
                          fontSize: 11.4,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _stepButton(
                  context: context,
                  done: hasCat,
                  label: AppHelper.translate('facility_add_category'),
                  onTap: onAddCategory,
                ),
                _stepButton(
                  context: context,
                  done: hasFund,
                  label: AppHelper.translate('facility_add_funding_source'),
                  onTap: onAddFunding,
                ),
                _stepButton(
                  context: context,
                  done: hasRoom,
                  label: AppHelper.translate('facility_add_room'),
                  onTap: onAddRoom,
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _stepButton({
    required BuildContext context,
    required bool done,
    required String label,
    required VoidCallback onTap,
  }) {
    final color = done ? const Color(0xFF23C16B) : const Color(0xFF5B8DEF);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: done ? color.withOpacity(0.14) : AppTheme.cardBg(context),
          borderRadius: BorderRadius.circular(10),
          boxShadow: done ? null : _softCardShadow(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? Remix.checkbox_circle_line : Remix.add_line,
              size: 14.5,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================================
/// 2. TAB 1: BARANG MASUK / PENERIMAAN PER SEMESTER (BAST MASUK)
/// ============================================================================
class FacilityReceiptsTabView extends StatelessWidget {
  final SchoolFacilityController controller;
  final VoidCallback onReceiveGoods;
  final VoidCallback onBulkImport;

  const FacilityReceiptsTabView({
    super.key,
    required this.controller,
    required this.onReceiveGoods,
    required this.onBulkImport,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final summaries = controller.semesterReceiptSummaries.toList();
      final list = controller.filteredReceipts.toList();
      final semKeys = controller.availableSemesterKeys.toList();
      final selSem = controller.receiptSemesterFilter.value;
      final selMode = controller.receiptModeFilter.value;
      final unlinked = controller.unlinkedLegacyAssetCount.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Action Header Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context),
              borderRadius: BorderRadius.circular(16),
              boxShadow: _softCardShadow(),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('facility_receipts_header_title'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    Text(
                      AppHelper.translate('facility_receipts_header_sub'),
                      style: TextStyle(
                        fontSize: 11.4,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: onReceiveGoods,
                      icon: const Icon(Remix.add_line, size: 16),
                      label: Text(
                        AppHelper.translate('facility_receive_button'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _softActionBtn(
                      icon: Remix.file_excel_2_line,
                      label: AppHelper.translate('facility_bulk_import_btn'),
                      color: const Color(0xFF16A34A),
                      onTap: onBulkImport,
                    ),
                    _softActionBtn(
                      icon: Remix.ri_file_pdf_2_line,
                      label: AppHelper.translate('facility_print_semester_pdf'),
                      color: const Color(0xFF5B8DEF),
                      onTap: () => controller.printSemesterReceiptReportPdf(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Semester Summary Strip (Tap card to filter!)
          if (summaries.isNotEmpty) ...[
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: summaries.length,
                separatorBuilder: (_, __) => const SizedBox(width: 9),
                itemBuilder: (ctx, i) {
                  final s = summaries[i];
                  final isSel = selSem == s.semesterKey;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      controller.receiptSemesterFilter.value = isSel ? 'all' : s.semesterKey;
                      controller.applyReceiptFilters();
                    },
                    child: Container(
                      width: 215,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFF0D9488).withOpacity(0.13) : AppTheme.cardBg(ctx),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: isSel
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF0D9488).withOpacity(0.12),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : _softCardShadow(),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            controller.formatSemesterLabel(
                              s.academicYear,
                              s.semester,
                              shortLabel: true,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: isSel ? const Color(0xFF0D9488) : AppTheme.textMain(ctx),
                            ),
                          ),
                          Text(
                            '${s.totalUnits} ${AppHelper.translate("facility_unit_short")}  •  ${s.txCount} ${AppHelper.translate("facility_receipt_tx_short")}',
                            style: TextStyle(
                              fontSize: 11.2,
                              color: AppTheme.textSub(ctx),
                            ),
                          ),
                          Text(
                            controller.formatRupiah(s.totalValue),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Legacy Asset Sync Helper (only if older assets lack receipt records)
          if (unlinked > 0) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.1),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  const Icon(
                    Remix.history_line,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '$unlinked ${AppHelper.translate("facility_legacy_unlinked_hint")}',
                      style: TextStyle(
                        fontSize: 11.6,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => controller.syncLegacyAssetsToReceipts(context),
                    child: Text(
                      AppHelper.translate('facility_sync_legacy_btn'),
                      style: const TextStyle(
                        fontSize: 11.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Clean Filter Bar
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 225,
                child: DropdownButtonFormField<String>(
                  value: semKeys.contains(selSem) ? selSem : 'all',
                  isExpanded: true,
                  isDense: true,
                  iconSize: 20,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textMain(context),
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: AppTheme.subtleBg(context),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(
                        AppHelper.translate('facility_all_semesters'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    ...semKeys.map(
                      (k) => DropdownMenuItem(
                        value: k,
                        child: Text(
                          controller.formatSemesterKeyLabel(
                            k,
                            shortLabel: true,
                          ),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    controller.receiptSemesterFilter.value = v ?? 'all';
                    controller.applyReceiptFilters();
                  },
                ),
              ),
              _filterPill(
                context,
                selected: selMode == 'all',
                label: AppHelper.translate('all'),
                onTap: () {
                  controller.receiptModeFilter.value = 'all';
                  controller.applyReceiptFilters();
                },
              ),
              _filterPill(
                context,
                selected: selMode == 'new_asset',
                label: AppHelper.translate('facility_receipt_mode_new'),
                onTap: () {
                  controller.receiptModeFilter.value = 'new_asset';
                  controller.applyReceiptFilters();
                },
              ),
              _filterPill(
                context,
                selected: selMode == 'restock',
                label: AppHelper.translate('facility_receipt_mode_restock'),
                onTap: () {
                  controller.receiptModeFilter.value = 'restock';
                  controller.applyReceiptFilters();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Receipt List
          if (list.isEmpty)
            _emptyBox(
              context,
              icon: Remix.archive_drawer_line,
              message: AppHelper.translate('facility_empty_receipts'),
              action: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onReceiveGoods,
                icon: const Icon(Remix.add_line, size: 16),
                label: Text(AppHelper.translate('facility_receive_button')),
              ),
            )
          else
            Column(
              children: list.map((r) => _buildReceiptCard(context, r)).toList(),
            ),
        ],
      );
    });
  }

  Widget _buildReceiptCard(BuildContext context, FacilityReceiptModel r) {
    final dtStr = r.receivedAtMs > 0 ? DateFormat('dd MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(r.receivedAtMs)) : '-';
    final modeColor = r.receiptMode == 'restock' ? const Color(0xFF5B8DEF) : const Color(0xFF0D9488);
    final modeLabel = r.receiptMode == 'restock' ? AppHelper.translate('facility_receipt_mode_restock') : AppHelper.translate('facility_receipt_mode_new');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: _softCardShadow(),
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
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _softBadge(r.receiptCode, const Color(0xFF475569)),
                        _softBadge(modeLabel, modeColor),
                        _softBadge(
                          controller.formatSemesterLabel(
                            r.academicYear,
                            r.semester,
                            shortLabel: true,
                          ),
                          const Color(0xFF0D9488),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      r.assetName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${r.assetCode}  •  ${r.locationName}  •  $dtStr',
                      style: TextStyle(
                        fontSize: 11.6,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '+${r.receivedQty} ${r.unit}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                  if (r.totalPrice > 0)
                    Text(
                      controller.formatRupiah(r.totalPrice),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 12,
            runSpacing: 5,
            children: [
              if (r.fundingSource.isNotEmpty)
                Text(
                  '${AppHelper.translate("facility_funding_source")}: ${controller.fundingLabel(r.fundingSource)}',
                  style: TextStyle(
                    fontSize: 11.3,
                    color: AppTheme.textSub(context),
                  ),
                ),
              if (r.supplierName.isNotEmpty)
                Text(
                  '${AppHelper.translate("facility_supplier_name")}: ${r.supplierName}',
                  style: TextStyle(
                    fontSize: 11.3,
                    color: AppTheme.textSub(context),
                  ),
                ),
              if (r.bastNumber.isNotEmpty)
                Text(
                  '${AppHelper.translate("facility_bast_number")}: ${r.bastNumber}',
                  style: TextStyle(
                    fontSize: 11.3,
                    color: AppTheme.textSub(context),
                  ),
                ),
            ],
          ),
          if (r.evidenceImageUrls.isNotEmpty)
            FacilityEvidencePhotoStrip(
              imageUrls: r.evidenceImageUrls,
              label: AppHelper.translate('facility_receipt_photos'),
              lightboxTitle: '${r.receiptCode} • ${r.assetName}',
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _softActionBtn(
                icon: Remix.ri_file_pdf_2_line,
                label: AppHelper.translate('facility_print_bast_pdf'),
                color: const Color(0xFF0D9488),
                onTap: () => controller.printReceiptBastPdf(context, r),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// 3. TAB 3: KELOLA ASET (Sub-menu terpadu: Pindah Ruangan, Servis, Cek Fisik, Penghapusan, Riwayat)
/// ============================================================================
class FacilityManageTabView extends StatelessWidget {
  final SchoolFacilityController controller;
  final Widget Function() transferSectionBuilder;
  final Widget Function() logsSectionBuilder;
  final VoidCallback onAddMaintenance;
  final void Function(FacilityMaintenanceModel ticket) onCompleteMaintenance;
  final VoidCallback onStartOpname;
  final VoidCallback onAddDisposal;

  const FacilityManageTabView({
    super.key,
    required this.controller,
    required this.transferSectionBuilder,
    required this.logsSectionBuilder,
    required this.onAddMaintenance,
    required this.onCompleteMaintenance,
    required this.onStartOpname,
    required this.onAddDisposal,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final sub = controller.manageSubTab.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Clean Sub-Menu Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _manageSubPill(
                  context,
                  selected: sub == 0,
                  icon: Remix.arrow_left_right_line,
                  label: AppHelper.translate('facility_tab_transfers'),
                  count: controller.kpiTransfersCount.value,
                  onTap: () => controller.manageSubTab.value = 0,
                ),
                const SizedBox(width: 7),
                _manageSubPill(
                  context,
                  selected: sub == 1,
                  icon: Remix.tools_line,
                  label: AppHelper.translate('facility_tab_maintenance'),
                  count: controller.kpiActiveServiceTickets.value,
                  onTap: () => controller.manageSubTab.value = 1,
                ),
                const SizedBox(width: 7),
                _manageSubPill(
                  context,
                  selected: sub == 2,
                  icon: Remix.shield_check_line,
                  label: AppHelper.translate('facility_tab_opname'),
                  count: controller.opnames.length,
                  onTap: () => controller.manageSubTab.value = 2,
                ),
                const SizedBox(width: 7),
                _manageSubPill(
                  context,
                  selected: sub == 3,
                  icon: Remix.delete_bin_6_line,
                  label: AppHelper.translate('facility_tab_disposals'),
                  count: controller.filteredDisposals.length,
                  onTap: () => controller.manageSubTab.value = 3,
                ),
                const SizedBox(width: 7),
                _manageSubPill(
                  context,
                  selected: sub == 4,
                  icon: Remix.history_line,
                  label: AppHelper.translate('facility_tab_logs'),
                  count: controller.logs.length,
                  onTap: () => controller.manageSubTab.value = 4,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (sub == 0) transferSectionBuilder() else if (sub == 1) _buildMaintenanceSection(context) else if (sub == 2) _buildOpnameSection(context) else if (sub == 3) _buildDisposalSection(context) else logsSectionBuilder(),
        ],
      );
    });
  }

  Widget _manageSubPill(
    BuildContext context, {
    required bool selected,
    required IconData icon,
    required String label,
    required int count,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5B8DEF) : AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14.5,
              color: selected ? Colors.white : AppTheme.textSub(context),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.textMain(context),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white.withOpacity(0.22) : AppTheme.subtleBg(context),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppTheme.textSub(context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMaintenanceSection(BuildContext context) {
    final list = controller.filteredMaintenances.toList();
    final filter = controller.maintenanceStatusFilter.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 6,
              children: [
                _filterPill(
                  context,
                  selected: filter == 'all',
                  label: AppHelper.translate('all'),
                  onTap: () {
                    controller.maintenanceStatusFilter.value = 'all';
                    controller.applyMaintenanceFilters();
                  },
                ),
                _filterPill(
                  context,
                  selected: filter == 'in_progress',
                  label: AppHelper.translate('facility_service_in_progress'),
                  onTap: () {
                    controller.maintenanceStatusFilter.value = 'in_progress';
                    controller.applyMaintenanceFilters();
                  },
                ),
                _filterPill(
                  context,
                  selected: filter == 'completed',
                  label: AppHelper.translate('facility_service_completed'),
                  onTap: () {
                    controller.maintenanceStatusFilter.value = 'completed';
                    controller.applyMaintenanceFilters();
                  },
                ),
              ],
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onAddMaintenance,
              icon: const Icon(Remix.add_line, size: 16),
              label: Text(
                AppHelper.translate('facility_maintenance_add_btn'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          _emptyBox(
            context,
            icon: Remix.tools_line,
            message: AppHelper.translate('facility_empty_maintenance'),
          )
        else
          Column(
            children: list.map((m) {
              final done = m.status == 'completed';
              final cost = done && m.actualCost > 0 ? m.actualCost : m.estimatedCost;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _softBadge(
                          m.maintenanceCode,
                          done ? const Color(0xFF23C16B) : const Color(0xFFF59E0B),
                        ),
                        const SizedBox(width: 6),
                        _softBadge(
                          done
                              ? AppHelper.translate(
                                  'facility_service_completed',
                                )
                              : AppHelper.translate(
                                  'facility_service_in_progress',
                                ),
                          done ? const Color(0xFF23C16B) : const Color(0xFFF59E0B),
                        ),
                        const Spacer(),
                        Text(
                          controller.formatRupiah(cost),
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textMain(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${m.assetName} (${m.servicedQty} ${AppHelper.translate("facility_unit_short")})',
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    if (m.issueDescription.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        m.issueDescription,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                    if (m.vendorName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${AppHelper.translate("facility_vendor_name")}: ${m.vendorName}',
                        style: TextStyle(
                          fontSize: 11.2,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                    if (m.beforeImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: m.beforeImageUrls,
                        label: AppHelper.translate('facility_evidence_photos'),
                        lightboxTitle: '${m.maintenanceCode} • ${m.assetName}',
                        accentColor: const Color(0xFFF59E0B),
                      ),
                    if (m.afterImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: m.afterImageUrls,
                        label: AppHelper.translate(
                          'facility_service_completed',
                        ),
                        lightboxTitle: '${m.maintenanceCode} • ${m.assetName}',
                        accentColor: const Color(0xFF23C16B),
                      ),
                    if (!done) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            elevation: 0,
                            backgroundColor: const Color(0xFF23C16B),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => onCompleteMaintenance(m),
                          icon: const Icon(
                            Remix.checkbox_circle_line,
                            size: 14,
                          ),
                          label: Text(
                            AppHelper.translate(
                              'facility_maintenance_complete_btn',
                            ),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildOpnameSection(BuildContext context) {
    final list = controller.filteredOpnames.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                AppHelper.translate('facility_opname_section_sub'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSub(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFF5B8DEF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onStartOpname,
              icon: const Icon(Remix.shield_check_line, size: 16),
              label: Text(
                AppHelper.translate('facility_opname_start_btn'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          _emptyBox(
            context,
            icon: Remix.shield_check_line,
            message: AppHelper.translate('facility_empty_opnames'),
          )
        else
          Column(
            children: list.map((o) {
              final dt = o.opnameDateMs > 0
                  ? DateFormat('dd MMM yyyy').format(
                      DateTime.fromMillisecondsSinceEpoch(o.opnameDateMs),
                    )
                  : '-';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _softBadge(o.opnameCode, const Color(0xFF5B8DEF)),
                        const SizedBox(width: 6),
                        _softBadge(
                          controller.formatSemesterLabel(
                            o.academicYear,
                            o.semester,
                            shortLabel: true,
                          ),
                          const Color(0xFF0D9488),
                        ),
                        const Spacer(),
                        Text(
                          dt,
                          style: TextStyle(
                            fontSize: 11.2,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      o.scopeLocation == 'all' ? AppHelper.translate('facility_all_locations') : o.scopeLocation,
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppHelper.translate("facility_opname_checked")}: ${o.totalAssetsChecked}  •  ${AppHelper.translate("facility_cond_good")}: ${o.totalPhysicalGoodUnits}  •  ${AppHelper.translate("facility_opname_diff")}: ${o.discrepancyAssetCount}',
                      style: TextStyle(
                        fontSize: 11.6,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                    if (o.evidenceImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: o.evidenceImageUrls,
                        label: AppHelper.translate('facility_evidence_photos'),
                        lightboxTitle: o.opnameCode,
                      ),
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _softActionBtn(
                        icon: Remix.ri_file_pdf_2_line,
                        label: AppHelper.translate('facility_print_opname_pdf'),
                        color: const Color(0xFF5B8DEF),
                        onTap: () => controller.printStockOpnamePdf(context, o),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildDisposalSection(BuildContext context) {
    final list = controller.filteredDisposals.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                AppHelper.translate('facility_disposal_section_sub'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSub(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFFE56A63),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onAddDisposal,
              icon: const Icon(Remix.add_line, size: 16),
              label: Text(
                AppHelper.translate('facility_disposal_add_btn'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          _emptyBox(
            context,
            icon: Remix.delete_bin_6_line,
            message: AppHelper.translate('facility_empty_disposals'),
          )
        else
          Column(
            children: list.map((d) {
              final dt = d.disposedAtMs > 0
                  ? DateFormat('dd MMM yyyy').format(
                      DateTime.fromMillisecondsSinceEpoch(d.disposedAtMs),
                    )
                  : '-';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _softBadge(d.disposalCode, const Color(0xFFE56A63)),
                        const SizedBox(width: 6),
                        _softBadge(
                          controller.formatSemesterLabel(
                            d.academicYear,
                            d.semester,
                            shortLabel: true,
                          ),
                          const Color(0xFF475569),
                        ),
                        const Spacer(),
                        Text(
                          dt,
                          style: TextStyle(
                            fontSize: 11.2,
                            color: AppTheme.textSub(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${d.assetName} (-${d.disposedQty} ${d.unit})',
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${controller.disposalReasonLabel(d.reason)}  •  ${controller.disposalMethodLabel(d.method)}',
                      style: TextStyle(
                        fontSize: 11.6,
                        color: AppTheme.textSub(context),
                      ),
                    ),
                    if (d.evidenceImageUrls.isNotEmpty)
                      FacilityEvidencePhotoStrip(
                        imageUrls: d.evidenceImageUrls,
                        label: AppHelper.translate('facility_evidence_photos'),
                        lightboxTitle: '${d.disposalCode} • ${d.assetName}',
                        accentColor: const Color(0xFFE56A63),
                      ),
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _softActionBtn(
                        icon: Remix.ri_file_pdf_2_line,
                        label: AppHelper.translate(
                          'facility_print_disposal_pdf',
                        ),
                        color: const Color(0xFFE56A63),
                        onTap: () => controller.printDisposalBastPdf(context, d),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

/// ============================================================================
/// 4. TAB 4: MASTER DATA (100% BUATAN PENGGUNA — TANPA DEFAULT / SEED)
/// ============================================================================
class FacilityMasterDataTabView extends StatelessWidget {
  final SchoolFacilityController controller;
  final VoidCallback onAddCategory;
  final void Function(FacilityCategoryModel cat) onEditCategory;
  final void Function(FacilityCategoryModel cat) onDeleteCategory;
  final VoidCallback onAddFunding;
  final void Function(FacilityFundingSourceModel item) onEditFunding;
  final void Function(FacilityFundingSourceModel item) onDeleteFunding;
  final VoidCallback onAddRoom;
  final void Function(FacilityRoomModel room) onEditRoom;
  final void Function(FacilityRoomModel room) onDeleteRoom;

  const FacilityMasterDataTabView({
    super.key,
    required this.controller,
    required this.onAddCategory,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onAddFunding,
    required this.onEditFunding,
    required this.onDeleteFunding,
    required this.onAddRoom,
    required this.onEditRoom,
    required this.onDeleteRoom,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final cats = controller.categories.toList();
      final funds = controller.fundingSources.toList();
      final rooms = controller.rooms.toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: Categories
          _masterSectionCard(
            context: context,
            icon: Remix.price_tag_3_line,
            accent: const Color(0xFF5B8DEF),
            title: '${AppHelper.translate("facility_category_label")} (${cats.length})',
            subtitle: AppHelper.translate('facility_master_cat_sub'),
            addLabel: AppHelper.translate('facility_add_category'),
            onAdd: onAddCategory,
            body: cats.isEmpty
                ? _inlineEmpty(
                    context,
                    AppHelper.translate('facility_empty_categories'),
                  )
                : Column(
                    children: cats.map((c) {
                      final color = _parseHexColor(c.colorHex);
                      final count = controller.assets
                          .where(
                            (a) => a.status != 'disposed' && a.categoryId == c.id,
                          )
                          .fold<int>(0, (s, a) => s + a.quantity);
                      return _masterRow(
                        context: context,
                        leading: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            c.code,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                        title: c.name,
                        subtitle: '${c.description.isNotEmpty ? "${c.description}  •  " : ""}$count ${AppHelper.translate("facility_unit_short")}',
                        onEdit: () => onEditCategory(c),
                        onDelete: () => onDeleteCategory(c),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 12),

          // Section 2: Funding Sources (100% user-created, editable & deletable)
          _masterSectionCard(
            context: context,
            icon: Remix.hand_coin_line,
            accent: const Color(0xFF0D9488),
            title: '${AppHelper.translate("facility_funding_sources_section")} (${funds.length})',
            subtitle: AppHelper.translate('facility_master_funding_sub'),
            addLabel: AppHelper.translate('facility_add_funding_source'),
            onAdd: onAddFunding,
            body: funds.isEmpty
                ? _inlineEmpty(
                    context,
                    AppHelper.translate('facility_empty_funding_sources'),
                  )
                : Column(
                    children: funds.map((f) {
                      return _masterRow(
                        context: context,
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            f.code.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                        ),
                        title: f.name,
                        subtitle: f.description.isNotEmpty ? f.description : f.code,
                        onEdit: () => onEditFunding(f),
                        onDelete: () => onDeleteFunding(f),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 12),

          // Section 3: Rooms & PIC
          _masterSectionCard(
            context: context,
            icon: Remix.building_2_line,
            accent: const Color(0xFF8B5CF6),
            title: '${AppHelper.translate("facility_rooms_section")} (${rooms.length})',
            subtitle: AppHelper.translate('facility_master_rooms_sub'),
            addLabel: AppHelper.translate('facility_add_room'),
            onAdd: onAddRoom,
            body: rooms.isEmpty
                ? _inlineEmpty(
                    context,
                    AppHelper.translate('facility_empty_rooms'),
                  )
                : Column(
                    children: rooms.map((rm) {
                      final count = controller.assets
                          .where(
                            (a) => a.status != 'disposed' && a.locationName.trim().toLowerCase() == rm.name.trim().toLowerCase(),
                          )
                          .fold<int>(0, (s, a) => s + a.quantity);
                      return _masterRow(
                        context: context,
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            rm.code,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF8B5CF6),
                            ),
                          ),
                        ),
                        title: rm.name,
                        subtitle: '${controller.roomTypeLabel(rm.roomType)}${rm.buildingName.isNotEmpty ? " • ${rm.buildingName}" : ""}${rm.picName.isNotEmpty ? " • ${AppHelper.translate("facility_pic_label")}: ${rm.picName}" : ""} • $count ${AppHelper.translate("facility_unit_short")}',
                        extraAction: Tooltip(
                          message: AppHelper.translate(
                            'facility_print_kir_pdf',
                          ),
                          child: IconButton(
                            onPressed: () => controller.printRoomInventoryPdf(
                              context,
                              specificRoom: rm.name,
                            ),
                            icon: const Icon(
                              Remix.ri_file_pdf_2_line,
                              size: 16,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                        ),
                        onEdit: () => onEditRoom(rm),
                        onDelete: () => onDeleteRoom(rm),
                      );
                    }).toList(),
                  ),
          ),
        ],
      );
    });
  }

  Widget _masterSectionCard({
    required BuildContext context,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required String addLabel,
    required VoidCallback onAdd,
    required Widget body,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: _softCardShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 17, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMain(context),
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.2,
                          color: AppTheme.textSub(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                onPressed: onAdd,
                icon: const Icon(Remix.add_line, size: 15),
                label: Text(
                  addLabel,
                  style: const TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }

  Widget _inlineEmpty(BuildContext context, String msg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: AppTheme.subtleBg(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        msg,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: AppTheme.textSub(context)),
      ),
    );
  }

  Widget _masterRow({
    required BuildContext context,
    required Widget leading,
    required String title,
    required String subtitle,
    Widget? extraAction,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.subtleBg(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMain(context),
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.2,
                      color: AppTheme.textSub(context),
                    ),
                  ),
              ],
            ),
          ),
          if (extraAction != null) extraAction,
          Tooltip(
            message: AppHelper.translate('edit'),
            child: IconButton(
              onPressed: onEdit,
              icon: Icon(
                Remix.edit_line,
                size: 16,
                color: AppTheme.textSub(context),
              ),
            ),
          ),
          Tooltip(
            message: AppHelper.translate('delete'),
            child: IconButton(
              onPressed: onDelete,
              icon: const Icon(
                Remix.delete_bin_6_line,
                size: 16,
                color: Color(0xFFE56A63),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _filterPill(
  BuildContext context, {
  required bool selected,
  required String label,
  required VoidCallback onTap,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF0D9488) : AppTheme.subtleBg(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.6,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : AppTheme.textMain(context),
        ),
      ),
    ),
  );
}
