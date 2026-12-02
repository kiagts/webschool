import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/school_facility_controller.dart';
import 'facility_extended_modals.dart';
import 'facility_media_widgets.dart';

/// ============================================================================
/// 1. BUAT TIKET SERVIS / PEMELIHARAAN BARANG
/// ============================================================================
class FacilityMaintenanceCreateDialog {
  static Future<FacilityMaintenanceModel?> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    FacilityAssetModel? initialAsset,
    Future<FacilityFundingSourceModel?> Function()? onQuickAddFunding,
  }) async {
    final activeAssets = controller.assets
        .where((a) => a.status != 'disposed')
        .toList();
    if (activeAssets.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('facility_empty_assets'));
      return null;
    }

    final assetVN = ValueNotifier<FacilityAssetModel>(
      initialAsset != null && activeAssets.any((a) => a.id == initialAsset.id)
          ? activeAssets.firstWhere((a) => a.id == initialAsset.id)
          : activeAssets.first,
    );
    final initDamaged =
        assetVN.value.damagedMinorQty + assetVN.value.damagedHeavyQty;
    final poolVN = ValueNotifier<String>(
      initDamaged > 0 ? 'damaged' : 'available',
    );
    final fundingVN = ValueNotifier<String>(
      controller.fundingSources.isNotEmpty
          ? controller.fundingSources.first.code
          : '',
    );
    final estDoneVN = ValueNotifier<DateTime?>(null);
    final existingUrlsVN = ValueNotifier<List<String>>(const []);
    final pickedFilesVN = ValueNotifier<List<XFile>>(const []);

    final qtyCtrl = TextEditingController(text: '1');
    final issueCtrl = TextEditingController();
    final vendorCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final estCostCtrl = TextEditingController(text: '0');

    final result = await showDialog<FacilityMaintenanceModel?>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 690),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Remix.tools_line,
                      size: 19,
                      color: Color(0xFFF59E0B),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        AppHelper.translate('facility_maintenance_add_title'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMain(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Remix.close_line,
                        size: 18,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ValueListenableBuilder<FacilityAssetModel>(
                        valueListenable: assetVN,
                        builder: (_, sel, __) {
                          final dmgPool =
                              sel.damagedMinorQty + sel.damagedHeavyQty;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<FacilityAssetModel>(
                                value: sel,
                                isExpanded: true,
                                decoration: facilityModalInputDeco(
                                  ctx,
                                  '${AppHelper.translate("facility_select_asset")} *',
                                ),
                                items: activeAssets
                                    .map(
                                      (a) => DropdownMenuItem(
                                        value: a,
                                        child: Text(
                                          '${a.name} (${a.assetCode} • ${a.locationName})',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (a) {
                                  if (a == null) return;
                                  assetVN.value = a;
                                  final d =
                                      a.damagedMinorQty + a.damagedHeavyQty;
                                  poolVN.value = d > 0
                                      ? 'damaged'
                                      : 'available';
                                },
                              ),
                              const SizedBox(height: 8),
                              ValueListenableBuilder<String>(
                                valueListenable: poolVN,
                                builder: (_, pool, __) => Row(
                                  children: [
                                    Expanded(
                                      child: _poolChip(
                                        ctx: ctx,
                                        selected: pool == 'damaged',
                                        label:
                                            '${AppHelper.translate("facility_service_pool_damaged")} ($dmgPool)',
                                        color: const Color(0xFFE56A63),
                                        onTap: () => poolVN.value = 'damaged',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _poolChip(
                                        ctx: ctx,
                                        selected: pool == 'available',
                                        label:
                                            '${AppHelper.translate("facility_service_pool_routine")} (${sel.availableQty})',
                                        color: const Color(0xFF5B8DEF),
                                        onTap: () => poolVN.value = 'available',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration: facilityModalInputDeco(
                                ctx,
                                '${AppHelper.translate("facility_affected_qty")} *',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: estCostCtrl,
                              keyboardType: TextInputType.number,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_estimated_cost'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: issueCtrl,
                        maxLines: 2,
                        decoration: facilityModalInputDeco(
                          ctx,
                          '${AppHelper.translate("facility_issue_description")} *',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: vendorCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_vendor_name'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: contactCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_vendor_contact'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Obx(() {
                        final sources = controller.fundingSources.toList();
                        return ValueListenableBuilder<String>(
                          valueListenable: fundingVN,
                          builder: (_, curFund, __) {
                            final safeVal =
                                sources.any((s) => s.code == curFund)
                                ? curFund
                                : '';
                            return Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: safeVal,
                                    isExpanded: true,
                                    decoration: facilityModalInputDeco(
                                      ctx,
                                      AppHelper.translate(
                                        'facility_funding_source',
                                      ),
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: '',
                                        child: Text(
                                          AppHelper.translate(
                                            'facility_funding_none',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12.2,
                                            color: AppTheme.textSub(ctx),
                                          ),
                                        ),
                                      ),
                                      ...sources.map(
                                        (s) => DropdownMenuItem(
                                          value: s.code,
                                          child: Text(
                                            s.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) => fundingVN.value = v ?? '',
                                  ),
                                ),
                                if (onQuickAddFunding != null) ...[
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: AppHelper.translate(
                                      'facility_add_funding_source',
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () async {
                                        final created =
                                            await onQuickAddFunding();
                                        if (created != null) {
                                          fundingVN.value = created.code;
                                        }
                                      },
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF5B8DEF)
                                              .withOpacity(0.11),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF5B8DEF)
                                                .withOpacity(0.35),
                                          ),
                                        ),
                                        child: const Icon(
                                          Remix.add_line,
                                          size: 18,
                                          color: Color(0xFF5B8DEF),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        );
                      }),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: estDoneVN,
                        builder: (_, estDt, __) => InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate:
                                  estDt ??
                                  DateTime.now().add(const Duration(days: 7)),
                              firstDate: DateTime.now().subtract(
                                const Duration(days: 30),
                              ),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) estDoneVN.value = picked;
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.borderColor(ctx),
                                width: 0.85,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Remix.calendar_2_line,
                                  size: 15,
                                  color: AppTheme.textSub(ctx),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    estDt == null
                                        ? AppHelper.translate(
                                            'facility_estimated_done_date',
                                          )
                                        : '${AppHelper.translate("facility_estimated_done_date")}: ${DateFormat("dd MMM yyyy").format(estDt)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: estDt == null
                                          ? AppTheme.textSub(ctx)
                                          : AppTheme.textMain(ctx),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FacilityMultiPhotoPicker(
                        existingUrlsVN: existingUrlsVN,
                        pickedFilesVN: pickedFilesVN,
                        title: AppHelper.translate('facility_evidence_photos'),
                        subtitle: AppHelper.translate(
                          'facility_evidence_photos_hint',
                        ),
                        accentColor: const Color(0xFFF59E0B),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(AppHelper.translate('cancel')),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: controller.isSaving.value
                            ? null
                            : () async {
                                if (issueCtrl.text.trim().isEmpty) {
                                  AppSnackbar.error(
                                    ctx,
                                    AppHelper.translate('fill_required_field'),
                                  );
                                  return;
                                }
                                final qty =
                                    int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                final cost =
                                    double.tryParse(
                                      estCostCtrl.text.trim().replaceAll(
                                        RegExp(r'[^0-9.]'),
                                        '',
                                      ),
                                    ) ??
                                    0;
                                final created = await controller
                                    .createMaintenanceTicket(
                                      context: ctx,
                                      asset: assetVN.value,
                                      servicedQty: qty,
                                      sourcePool: poolVN.value,
                                      issueDescription: issueCtrl.text,
                                      vendorName: vendorCtrl.text,
                                      vendorContact: contactCtrl.text,
                                      fundingSource: fundingVN.value,
                                      estimatedCost: cost,
                                      estimatedDoneAtMs: estDoneVN
                                          .value
                                          ?.millisecondsSinceEpoch,
                                      beforePhotos: pickedFilesVN.value,
                                    );
                                if (created != null && ctx.mounted) {
                                  Navigator.pop(ctx, created);
                                }
                              },
                        child: Text(AppHelper.translate('save')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    assetVN.dispose();
    poolVN.dispose();
    fundingVN.dispose();
    estDoneVN.dispose();
    existingUrlsVN.dispose();
    pickedFilesVN.dispose();
    qtyCtrl.dispose();
    issueCtrl.dispose();
    vendorCtrl.dispose();
    contactCtrl.dispose();
    estCostCtrl.dispose();
    return result;
  }

  static Widget _poolChip({
    required BuildContext ctx,
    required bool selected,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.14) : AppTheme.subtleBg(ctx),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? color : AppTheme.borderColor(ctx),
            width: 0.9,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w600,
            color: selected ? color : AppTheme.textMain(ctx),
          ),
        ),
      ),
    );
  }
}

/// ============================================================================
/// 2. SELESAIKAN TIKET SERVIS / PEMELIHARAAN
/// ============================================================================
class FacilityMaintenanceCompleteDialog {
  static Future<bool> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    required FacilityMaintenanceModel ticket,
  }) async {
    final resultCondVN = ValueNotifier<String>('good');
    final existingUrlsVN = ValueNotifier<List<String>>(const []);
    final pickedFilesVN = ValueNotifier<List<XFile>>(const []);
    final costCtrl = TextEditingController(
      text: ticket.estimatedCost > 0
          ? ticket.estimatedCost.toInt().toString()
          : '0',
    );
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Remix.checkbox_circle_line,
                        size: 19,
                        color: Color(0xFF23C16B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppHelper.translate(
                            'facility_maintenance_complete_title',
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textMain(ctx),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${ticket.maintenanceCode}  •  ${ticket.assetName} (${ticket.servicedQty})',
                    style: TextStyle(
                      fontSize: 11.8,
                      color: AppTheme.textSub(ctx),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<String>(
                    valueListenable: resultCondVN,
                    builder: (_, res, __) => Row(
                      children: [
                        Expanded(
                          child: FacilityMaintenanceCreateDialog._poolChip(
                            ctx: ctx,
                            selected: res == 'good',
                            label: AppHelper.translate(
                              'facility_service_result_good',
                            ),
                            color: const Color(0xFF23C16B),
                            onTap: () => resultCondVN.value = 'good',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FacilityMaintenanceCreateDialog._poolChip(
                            ctx: ctx,
                            selected: res == 'heavy_damage',
                            label: AppHelper.translate(
                              'facility_service_result_unrepairable',
                            ),
                            color: const Color(0xFFE56A63),
                            onTap: () => resultCondVN.value = 'heavy_damage',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: facilityModalInputDeco(
                      ctx,
                      AppHelper.translate('facility_actual_cost'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: facilityModalInputDeco(
                      ctx,
                      AppHelper.translate('facility_resolution_notes'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FacilityMultiPhotoPicker(
                    existingUrlsVN: existingUrlsVN,
                    pickedFilesVN: pickedFilesVN,
                    title: AppHelper.translate('facility_evidence_photos'),
                    accentColor: const Color(0xFF23C16B),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(AppHelper.translate('cancel')),
                      ),
                      const SizedBox(width: 8),
                      Obx(
                        () => ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF23C16B),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: controller.isSaving.value
                              ? null
                              : () async {
                                  final cost =
                                      double.tryParse(
                                        costCtrl.text.trim().replaceAll(
                                          RegExp(r'[^0-9.]'),
                                          '',
                                        ),
                                      ) ??
                                      0;
                                  final done = await controller
                                      .completeMaintenanceTicket(
                                        context: ctx,
                                        ticket: ticket,
                                        resultCondition: resultCondVN.value,
                                        actualCost: cost,
                                        resolutionNotes: notesCtrl.text,
                                        afterPhotos: pickedFilesVN.value,
                                      );
                                  if (done && ctx.mounted) {
                                    Navigator.pop(ctx, true);
                                  }
                                },
                          child: Text(AppHelper.translate('save')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    resultCondVN.dispose();
    existingUrlsVN.dispose();
    pickedFilesVN.dispose();
    costCtrl.dispose();
    notesCtrl.dispose();
    return ok == true;
  }
}

/// ============================================================================
/// 3. CEK FISIK / STOCK OPNAME PER SEMESTER
/// ============================================================================
class FacilityStockOpnameFormDialog {
  static Future<FacilityStockOpnameModel?> show({
    required BuildContext context,
    required SchoolFacilityController controller,
  }) async {
    final now = DateTime.now();
    final dateVN = ValueNotifier<DateTime>(now);
    final ayVN = ValueNotifier<String>(
      FacilitySemesterHelper.academicYearFromDate(now),
    );
    final semVN = ValueNotifier<int>(
      FacilitySemesterHelper.semesterFromDate(now),
    );
    final scopeVN = ValueNotifier<String>('all');
    final autoAdjustVN = ValueNotifier<bool>(true);
    final auditorCtrl = TextEditingController(
      text: controller.currentUser?.name ?? '',
    );
    final notesCtrl = TextEditingController();
    final existingUrlsVN = ValueNotifier<List<String>>(const []);
    final pickedFilesVN = ValueNotifier<List<XFile>>(const []);

    final Map<String, ({int good, int minor, int heavy, int lost})> counts = {};

    List<FacilityAssetModel> scopedAssets(String scope) {
      return controller.assets.where((a) {
        if (a.status == 'disposed') return false;
        if (scope != 'all' && a.locationName.trim() != scope) return false;
        return true;
      }).toList();
    }

    ({int good, int minor, int heavy, int lost}) getRow(FacilityAssetModel a) {
      return counts.putIfAbsent(
        a.id,
        () => (
          good: a.goodQty,
          minor: a.damagedMinorQty,
          heavy: a.damagedHeavyQty,
          lost: a.lostQty,
        ),
      );
    }

    final revisionVN = ValueNotifier<int>(0);

    final result = await showDialog<FacilityStockOpnameModel?>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Remix.shield_check_line,
                      size: 19,
                      color: Color(0xFF5B8DEF),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('facility_opname_start_title'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          Text(
                            AppHelper.translate('facility_opname_start_sub'),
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
                      icon: Icon(
                        Remix.close_line,
                        size: 18,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FacilitySemesterSectionPicker(
                        controller: controller,
                        dateVN: dateVN,
                        academicYearVN: ayVN,
                        semesterVN: semVN,
                        dateLabel: AppHelper.translate('facility_opname_date'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: scopeVN,
                              builder: (_, scope, __) {
                                final locs = controller.uniqueLocations
                                    .toList();
                                final safe =
                                    scope == 'all' || locs.contains(scope)
                                    ? scope
                                    : 'all';
                                return DropdownButtonFormField<String>(
                                  value: safe,
                                  isExpanded: true,
                                  decoration: facilityModalInputDeco(
                                    ctx,
                                    AppHelper.translate(
                                      'facility_opname_scope',
                                    ),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'all',
                                      child: Text(
                                        AppHelper.translate(
                                          'facility_all_locations',
                                        ),
                                        style: const TextStyle(fontSize: 12.2),
                                      ),
                                    ),
                                    ...locs.map(
                                      (l) => DropdownMenuItem(
                                        value: l,
                                        child: Text(
                                          l,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) scopeVN.value = v;
                                  },
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: auditorCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_auditor_name'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<bool>(
                        valueListenable: autoAdjustVN,
                        builder: (_, autoAdj, __) => SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: autoAdj,
                          onChanged: (v) => autoAdjustVN.value = v,
                          title: Text(
                            AppHelper.translate('facility_opname_auto_adjust'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ValueListenableBuilder<String>(
                        valueListenable: scopeVN,
                        builder: (_, scope, __) => ValueListenableBuilder<int>(
                          valueListenable: revisionVN,
                          builder: (_, ___, ____) {
                            final list = scopedAssets(scope);
                            if (list.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Center(
                                  child: Text(
                                    AppHelper.translate(
                                      'facility_empty_assets',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSub(ctx),
                                    ),
                                  ),
                                ),
                              );
                            }
                            return Column(
                              children: list.map((a) {
                                final r = getRow(a);
                                final isDiff =
                                    r.good != a.goodQty ||
                                    r.minor != a.damagedMinorQty ||
                                    r.heavy != a.damagedHeavyQty ||
                                    r.lost != a.lostQty;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isDiff
                                        ? const Color(0xFFF59E0B)
                                              .withOpacity(0.07)
                                        : AppTheme.subtleBg(ctx),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDiff
                                          ? const Color(0xFFF59E0B)
                                                .withOpacity(0.45)
                                          : AppTheme.borderColor(ctx),
                                      width: 0.85,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${a.name} (${a.assetCode})',
                                              style: TextStyle(
                                                fontSize: 12.2,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.textMain(ctx),
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${AppHelper.translate("facility_system_qty")}: ${a.quantity}',
                                            style: TextStyle(
                                              fontSize: 10.8,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textSub(ctx),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          _qtyStepper(
                                            ctx: ctx,
                                            label: AppHelper.translate(
                                              'facility_cond_good',
                                            ),
                                            value: r.good,
                                            color: const Color(0xFF23C16B),
                                            onChanged: (v) {
                                              counts[a.id] = (
                                                good: v,
                                                minor: r.minor,
                                                heavy: r.heavy,
                                                lost: r.lost,
                                              );
                                              revisionVN.value++;
                                            },
                                          ),
                                          _qtyStepper(
                                            ctx: ctx,
                                            label: AppHelper.translate(
                                              'facility_cond_minor',
                                            ),
                                            value: r.minor,
                                            color: const Color(0xFFF59E0B),
                                            onChanged: (v) {
                                              counts[a.id] = (
                                                good: r.good,
                                                minor: v,
                                                heavy: r.heavy,
                                                lost: r.lost,
                                              );
                                              revisionVN.value++;
                                            },
                                          ),
                                          _qtyStepper(
                                            ctx: ctx,
                                            label: AppHelper.translate(
                                              'facility_cond_heavy',
                                            ),
                                            value: r.heavy,
                                            color: const Color(0xFFE56A63),
                                            onChanged: (v) {
                                              counts[a.id] = (
                                                good: r.good,
                                                minor: r.minor,
                                                heavy: v,
                                                lost: r.lost,
                                              );
                                              revisionVN.value++;
                                            },
                                          ),
                                          _qtyStepper(
                                            ctx: ctx,
                                            label: AppHelper.translate(
                                              'facility_cond_lost',
                                            ),
                                            value: r.lost,
                                            color: const Color(0xFF64748B),
                                            onChanged: (v) {
                                              counts[a.id] = (
                                                good: r.good,
                                                minor: r.minor,
                                                heavy: r.heavy,
                                                lost: v,
                                              );
                                              revisionVN.value++;
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: facilityModalInputDeco(
                          ctx,
                          AppHelper.translate('notes'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FacilityMultiPhotoPicker(
                        existingUrlsVN: existingUrlsVN,
                        pickedFilesVN: pickedFilesVN,
                        title: AppHelper.translate('facility_evidence_photos'),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(AppHelper.translate('cancel')),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B8DEF),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: controller.isSaving.value
                            ? null
                            : () async {
                                final list = scopedAssets(scopeVN.value);
                                if (list.isEmpty) return;
                                final items = list.map((a) {
                                  final r = getRow(a);
                                  return FacilityStockOpnameItem(
                                    assetId: a.id,
                                    assetCode: a.assetCode,
                                    itemCode: a.itemCode,
                                    assetName: a.name,
                                    locationName: a.locationName,
                                    systemQty: a.quantity,
                                    systemGoodQty: a.goodQty,
                                    systemMinorDamageQty: a.damagedMinorQty,
                                    systemHeavyDamageQty: a.damagedHeavyQty,
                                    systemLostQty: a.lostQty,
                                    borrowedQty: a.borrowedQty,
                                    physicalGoodQty: r.good,
                                    physicalMinorDamageQty: r.minor,
                                    physicalHeavyDamageQty: r.heavy,
                                    physicalLostQty: r.lost,
                                  );
                                }).toList();
                                final saved = await controller.saveStockOpname(
                                  context: ctx,
                                  academicYear: ayVN.value,
                                  semester: semVN.value,
                                  scopeLocation: scopeVN.value,
                                  opnameDateMs:
                                      dateVN.value.millisecondsSinceEpoch,
                                  autoAdjust: autoAdjustVN.value,
                                  items: items,
                                  auditorName: auditorCtrl.text,
                                  notes: notesCtrl.text,
                                  evidencePhotos: pickedFilesVN.value,
                                );
                                if (saved != null && ctx.mounted) {
                                  Navigator.pop(ctx, saved);
                                }
                              },
                        child: Text(AppHelper.translate('save')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    dateVN.dispose();
    ayVN.dispose();
    semVN.dispose();
    scopeVN.dispose();
    autoAdjustVN.dispose();
    revisionVN.dispose();
    existingUrlsVN.dispose();
    pickedFilesVN.dispose();
    auditorCtrl.dispose();
    notesCtrl.dispose();
    return result;
  }

  static Widget _qtyStepper({
    required BuildContext ctx,
    required String label,
    required int value,
    required Color color,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(ctx),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.3,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: value > 0 ? () => onChanged(value - 1) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '-',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMain(ctx),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '$value',
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMain(ctx),
              ),
            ),
          ),
          InkWell(
            onTap: () => onChanged(value + 1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '+',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMain(ctx),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// 4. BERITA ACARA PENGHAPUSAN ASET RESMI (DISPOSAL)
/// ============================================================================
class FacilityDisposalFormDialog {
  static Future<FacilityDisposalModel?> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    FacilityAssetModel? initialAsset,
  }) async {
    final activeAssets = controller.assets
        .where(
          (a) => a.status != 'disposed' && (a.quantity - a.borrowedQty) > 0,
        )
        .toList();
    if (activeAssets.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('facility_empty_assets'));
      return null;
    }

    final now = DateTime.now();
    final assetVN = ValueNotifier<FacilityAssetModel>(
      initialAsset != null && activeAssets.any((a) => a.id == initialAsset.id)
          ? activeAssets.firstWhere((a) => a.id == initialAsset.id)
          : activeAssets.first,
    );
    final dateVN = ValueNotifier<DateTime>(now);
    final ayVN = ValueNotifier<String>(
      FacilitySemesterHelper.academicYearFromDate(now),
    );
    final semVN = ValueNotifier<int>(
      FacilitySemesterHelper.semesterFromDate(now),
    );
    final reasonVN = ValueNotifier<String>('heavy_damage');
    final methodVN = ValueNotifier<String>('written_off');
    final existingUrlsVN = ValueNotifier<List<String>>(const []);
    final pickedFilesVN = ValueNotifier<List<XFile>>(const []);

    final qtyCtrl = TextEditingController(text: '1');
    final skCtrl = TextEditingController();
    final approvedCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final result = await showDialog<FacilityDisposalModel?>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 690),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Remix.delete_bin_6_line,
                      size: 19,
                      color: Color(0xFFE56A63),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        AppHelper.translate('facility_disposal_add_title'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMain(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Remix.close_line,
                        size: 18,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FacilitySemesterSectionPicker(
                        controller: controller,
                        dateVN: dateVN,
                        academicYearVN: ayVN,
                        semesterVN: semVN,
                        dateLabel: AppHelper.translate(
                          'facility_disposal_date',
                        ),
                        accentColor: const Color(0xFFE56A63),
                      ),
                      const SizedBox(height: 11),
                      ValueListenableBuilder<FacilityAssetModel>(
                        valueListenable: assetVN,
                        builder: (_, sel, __) {
                          final maxDisp = sel.quantity - sel.borrowedQty;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<FacilityAssetModel>(
                                value: sel,
                                isExpanded: true,
                                decoration: facilityModalInputDeco(
                                  ctx,
                                  '${AppHelper.translate("facility_select_asset")} *',
                                ),
                                items: activeAssets
                                    .map(
                                      (a) => DropdownMenuItem(
                                        value: a,
                                        child: Text(
                                          '${a.name} (${a.assetCode} • ${a.quantity - a.borrowedQty} ${a.effectiveUnit})',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (a) {
                                  if (a != null) assetVN.value = a;
                                },
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 130,
                                    child: TextField(
                                      controller: qtyCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        '${AppHelper.translate("facility_disposal_qty")} (max $maxDisp)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: skCtrl,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        AppHelper.translate(
                                          'facility_disposal_sk_number',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: reasonVN,
                        builder: (_, val, __) =>
                            DropdownButtonFormField<String>(
                              value: val,
                              isExpanded: true,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_disposal_reason'),
                              ),
                              items:
                                  const [
                                        'heavy_damage',
                                        'lost',
                                        'donated',
                                        'obsolete',
                                        'other',
                                      ]
                                      .map(
                                        (r) => DropdownMenuItem(
                                          value: r,
                                          child: Text(
                                            controller.disposalReasonLabel(r),
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) reasonVN.value = v;
                              },
                            ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: methodVN,
                        builder: (_, val, __) =>
                            DropdownButtonFormField<String>(
                              value: val,
                              isExpanded: true,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_disposal_method'),
                              ),
                              items:
                                  const [
                                        'written_off',
                                        'stored_warehouse',
                                        'destroyed',
                                        'donated',
                                        'auctioned',
                                      ]
                                      .map(
                                        (m) => DropdownMenuItem(
                                          value: m,
                                          child: Text(
                                            controller.disposalMethodLabel(m),
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) methodVN.value = v;
                              },
                            ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: approvedCtrl,
                        decoration: facilityModalInputDeco(
                          ctx,
                          AppHelper.translate('facility_approved_by'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: facilityModalInputDeco(
                          ctx,
                          AppHelper.translate('notes'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FacilityMultiPhotoPicker(
                        existingUrlsVN: existingUrlsVN,
                        pickedFilesVN: pickedFilesVN,
                        title: AppHelper.translate('facility_evidence_photos'),
                        accentColor: const Color(0xFFE56A63),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(AppHelper.translate('cancel')),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE56A63),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: controller.isSaving.value
                            ? null
                            : () async {
                                final qty =
                                    int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                final saved = await controller
                                    .recordAssetDisposal(
                                      context: ctx,
                                      asset: assetVN.value,
                                      disposedQty: qty,
                                      academicYear: ayVN.value,
                                      semester: semVN.value,
                                      disposedAtMs:
                                          dateVN.value.millisecondsSinceEpoch,
                                      skOrBaNumber: skCtrl.text,
                                      reason: reasonVN.value,
                                      method: methodVN.value,
                                      approvedByName: approvedCtrl.text,
                                      notes: notesCtrl.text,
                                      evidencePhotos: pickedFilesVN.value,
                                    );
                                if (saved != null && ctx.mounted) {
                                  Navigator.pop(ctx, saved);
                                }
                              },
                        child: Text(AppHelper.translate('save')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    assetVN.dispose();
    dateVN.dispose();
    ayVN.dispose();
    semVN.dispose();
    reasonVN.dispose();
    methodVN.dispose();
    existingUrlsVN.dispose();
    pickedFilesVN.dispose();
    qtyCtrl.dispose();
    skCtrl.dispose();
    approvedCtrl.dispose();
    notesCtrl.dispose();
    return result;
  }
}

/// ============================================================================
/// 5. IMPORT EXCEL MASSAL (UNDUH TEMPLATE + TEMPEL DATA EXCEL/CSV)
/// ============================================================================
class FacilityBulkImportDialog {
  static Future<bool> show({
    required BuildContext context,
    required SchoolFacilityController controller,
  }) async {
    final now = DateTime.now();
    final dateVN = ValueNotifier<DateTime>(now);
    final ayVN = ValueNotifier<String>(
      FacilitySemesterHelper.academicYearFromDate(now),
    );
    final semVN = ValueNotifier<int>(
      FacilitySemesterHelper.semesterFromDate(now),
    );
    final pasteCtrl = TextEditingController();
    final draftsVN = ValueNotifier<List<FacilityBulkImportDraft>>(const []);

    void parseNow() {
      draftsVN.value = controller.parseBulkClipboardText(
        pasteCtrl.text,
        defaultAcademicYear: ayVN.value,
        defaultSemester: semVN.value,
      );
    }

    pasteCtrl.addListener(parseNow);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 710),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Remix.file_excel_2_line,
                      size: 19,
                      color: Color(0xFF16A34A),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('facility_bulk_import_title'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          Text(
                            AppHelper.translate('facility_bulk_import_sub'),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSub(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      icon: Icon(
                        Remix.close_line,
                        size: 18,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Step 1: Download Template
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withOpacity(0.07),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: const Color(0xFF16A34A).withOpacity(0.28),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppHelper.translate('facility_bulk_step1_desc'),
                                style: TextStyle(
                                  fontSize: 11.8,
                                  color: AppTheme.textMain(ctx),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  controller.downloadImportTemplateExcel(ctx),
                              icon: const Icon(
                                Remix.file_excel_2_line,
                                size: 15,
                              ),
                              label: Text(
                                AppHelper.translate(
                                  'facility_download_template',
                                ),
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 11),
                      FacilitySemesterSectionPicker(
                        controller: controller,
                        dateVN: dateVN,
                        academicYearVN: ayVN,
                        semesterVN: semVN,
                        title: AppHelper.translate(
                          'facility_bulk_default_semester',
                        ),
                      ),
                      const SizedBox(height: 11),
                      TextField(
                        controller: pasteCtrl,
                        maxLines: 6,
                        decoration: facilityModalInputDeco(
                          ctx,
                          AppHelper.translate('facility_bulk_paste_label'),
                          hint: AppHelper.translate('facility_bulk_paste_hint'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<List<FacilityBulkImportDraft>>(
                        valueListenable: draftsVN,
                        builder: (_, drafts, __) {
                          if (drafts.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          final totalUnits = drafts.fold<int>(
                            0,
                            (s, d) => s + d.quantity,
                          );
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.borderColor(ctx),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppHelper.translate("facility_bulk_preview_title")}: ${drafts.length} (${totalUnits} ${AppHelper.translate("facility_unit_short")})',
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...drafts
                                    .take(6)
                                    .map(
                                      (d) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 3,
                                        ),
                                        child: Text(
                                          '• ${d.name}  |  ${d.quantity} ${d.unit}  |  ${d.locationName}  |  ${controller.formatSemesterLabel(d.academicYear, d.semester, shortLabel: true)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.2,
                                            color: AppTheme.textSub(ctx),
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
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(AppHelper.translate('cancel')),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<List<FacilityBulkImportDraft>>(
                      valueListenable: draftsVN,
                      builder: (_, drafts, __) => Obx(
                        () => ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: controller.isSaving.value || drafts.isEmpty
                              ? null
                              : () async {
                                  final done = await controller
                                      .bulkImportAssets(
                                        context: ctx,
                                        drafts: drafts,
                                      );
                                  if (done && ctx.mounted) {
                                    Navigator.pop(ctx, true);
                                  }
                                },
                          icon: const Icon(Remix.save_line, size: 15),
                          label: Text(
                            '${AppHelper.translate("facility_bulk_import_btn")} (${drafts.length})',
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
      ),
    );

    dateVN.dispose();
    ayVN.dispose();
    semVN.dispose();
    draftsVN.dispose();
    pasteCtrl.dispose();
    return ok == true;
  }
}
