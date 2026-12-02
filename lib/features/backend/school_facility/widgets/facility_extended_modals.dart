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
import 'facility_media_widgets.dart';

/// Input decoration standar ringan & rapi untuk semua modal SARPRAS.
InputDecoration facilityModalInputDeco(
  BuildContext ctx,
  String label, {
  String? hint,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffixIcon,
    isDense: true,
    filled: true,
    fillColor: AppTheme.subtleBg(ctx),
    labelStyle: TextStyle(fontSize: 12, color: AppTheme.textSub(ctx)),
    hintStyle: TextStyle(
      fontSize: 12,
      color: AppTheme.textSub(ctx).withOpacity(0.65),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppTheme.borderColor(ctx), width: 0.85),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppTheme.borderColor(ctx), width: 0.85),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFF5B8DEF), width: 1.3),
    ),
  );
}

/// Pemilih Periode Semester Penerimaan Barang: Tanggal, Tahun Ajaran, & Semester (Ganjil/Genap).
class FacilitySemesterSectionPicker extends StatelessWidget {
  final SchoolFacilityController controller;
  final ValueNotifier<DateTime> dateVN;
  final ValueNotifier<String> academicYearVN;
  final ValueNotifier<int> semesterVN;
  final String? title;
  final String? dateLabel;
  final Color accentColor;

  const FacilitySemesterSectionPicker({
    super.key,
    required this.controller,
    required this.dateVN,
    required this.academicYearVN,
    required this.semesterVN,
    this.title,
    this.dateLabel,
    this.accentColor = const Color(0xFF5B8DEF),
  });

  @override
  Widget build(BuildContext context) {
    final ayOptions = controller.academicYearOptions;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.055),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accentColor.withOpacity(0.24), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.calendar_event_line, size: 15, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title ?? AppHelper.translate('facility_receipt_period_title'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMain(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<DateTime>(
                  valueListenable: dateVN,
                  builder: (ctx, dt, _) => InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: dt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(DateTime.now().year + 2, 12, 31),
                      );
                      if (picked != null) {
                        dateVN.value = picked;
                        academicYearVN.value =
                            FacilitySemesterHelper.academicYearFromDate(picked);
                        semesterVN.value =
                            FacilitySemesterHelper.semesterFromDate(picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg(ctx),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: AppTheme.borderColor(ctx),
                          width: 0.85,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Remix.calendar_2_line,
                            size: 14,
                            color: accentColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dateLabel ??
                                      AppHelper.translate(
                                        'facility_received_date',
                                      ),
                                  style: TextStyle(
                                    fontSize: 9.8,
                                    color: AppTheme.textSub(ctx),
                                  ),
                                ),
                                Text(
                                  DateFormat('dd MMM yyyy').format(dt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMain(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: academicYearVN,
                  builder: (ctx, ay, _) {
                    final items = ayOptions.contains(ay)
                        ? ayOptions
                        : [ay, ...ayOptions];
                    return DropdownButtonFormField<String>(
                      value: ay,
                      isExpanded: true,
                      decoration: facilityModalInputDeco(
                        ctx,
                        AppHelper.translate('facility_academic_year'),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMain(ctx),
                      ),
                      items: items
                          .map(
                            (e) => DropdownMenuItem(value: e, child: Text(e)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) academicYearVN.value = v;
                      },
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<int>(
            valueListenable: semesterVN,
            builder: (ctx, sem, _) => Row(
              children: [
                Expanded(
                  child: _semesterTogglePill(
                    ctx: ctx,
                    selected: sem == 1,
                    label: AppHelper.translate('facility_semester_ganjil'),
                    accent: accentColor,
                    onTap: () => semesterVN.value = 1,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _semesterTogglePill(
                    ctx: ctx,
                    selected: sem == 2,
                    label: AppHelper.translate('facility_semester_genap'),
                    accent: accentColor,
                    onTap: () => semesterVN.value = 2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _semesterTogglePill({
    required BuildContext ctx,
    required bool selected,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : AppTheme.cardBg(ctx),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? accent : AppTheme.borderColor(ctx),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected
                  ? Remix.checkbox_circle_line
                  : Remix.checkbox_blank_circle_line,
              size: 14,
              color: selected ? Colors.white : AppTheme.textSub(ctx),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.textMain(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Strip pilihan cepat Ruangan (100% dari data pengguna) + tombol cepat buat ruangan baru.
class FacilityRoomQuickChips extends StatelessWidget {
  final SchoolFacilityController controller;
  final TextEditingController locationCtrl;
  final Future<void> Function()? onQuickAddRoom;

  const FacilityRoomQuickChips({
    super.key,
    required this.controller,
    required this.locationCtrl,
    this.onQuickAddRoom,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final roomNames = controller.uniqueLocations.toList();
      if (roomNames.isEmpty && onQuickAddRoom == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: SizedBox(
          height: 30,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              if (onQuickAddRoom != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onQuickAddRoom!(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B8DEF).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFF5B8DEF).withOpacity(0.35),
                          width: 0.85,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Remix.add_line,
                            size: 13,
                            color: Color(0xFF5B8DEF),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate('facility_add_room'),
                            style: const TextStyle(
                              fontSize: 10.8,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF5B8DEF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final loc in roomNames)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => locationCtrl.text = loc,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.subtleBg(context),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.borderColor(context),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.map_pin_2_line,
                            size: 11.5,
                            color: AppTheme.textSub(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            loc,
                            style: TextStyle(
                              fontSize: 10.8,
                              color: AppTheme.textMain(context),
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
      );
    });
  }
}

/// ============================================================================
/// 1. UNIFIED MODAL: "+ BARANG MASUK" (Penerimaan Barang Baru / Tambah Stok)
/// Form bertahap super mudah: Data Pokok di atas, Detail Lanjutan & Foto dapat dibuka bila perlu.
/// ============================================================================
class FacilityReceiptFormDialog {
  static Future<FacilityReceiptModel?> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    FacilityAssetModel? initialAssetForRestock,
    Future<FacilityCategoryModel?> Function()? onQuickAddCategory,
    Future<FacilityFundingSourceModel?> Function()? onQuickAddFunding,
    Future<FacilityRoomModel?> Function()? onQuickAddRoom,
  }) async {
    final now = DateTime.now();
    final modeVN = ValueNotifier<String>(
      initialAssetForRestock != null ? 'restock' : 'new_asset',
    );
    final selectedRestockVN = ValueNotifier<FacilityAssetModel?>(
      initialAssetForRestock,
    );
    final dateVN = ValueNotifier<DateTime>(now);
    final ayVN = ValueNotifier<String>(
      FacilitySemesterHelper.academicYearFromDate(now),
    );
    final semVN = ValueNotifier<int>(
      FacilitySemesterHelper.semesterFromDate(now),
    );
    final catIdVN = ValueNotifier<String>(
      controller.categories.isNotEmpty ? controller.categories.first.id : '',
    );
    final fundingVN = ValueNotifier<String>(
      initialAssetForRestock != null
          ? initialAssetForRestock.fundingSource
          : (controller.fundingSources.isNotEmpty
                ? controller.fundingSources.first.code
                : ''),
    );
    final unitVN = ValueNotifier<String>(
      initialAssetForRestock?.effectiveUnit ?? 'Unit',
    );
    final showAdvancedVN = ValueNotifier<bool>(false);
    final existingUrlsVN = ValueNotifier<List<String>>(const []);
    final pickedFilesVN = ValueNotifier<List<XFile>>(const []);

    final nameCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController(
      text:
          initialAssetForRestock != null &&
              initialAssetForRestock.acquisitionPrice > 0
          ? initialAssetForRestock.acquisitionPrice.toInt().toString()
          : '0',
    );
    final assetCodeCtrl = TextEditingController();
    final itemCodeCtrl = TextEditingController();
    final nupCtrl = TextEditingController();
    final brandCtrl = TextEditingController();
    final serialCtrl = TextEditingController();
    final bastCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final receiverCtrl = TextEditingController(
      text: controller.currentUser?.name ?? '',
    );
    final damagedQtyCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    final totalPreviewVN = ValueNotifier<double>(0);

    void updateTotalPreview() {
      final q = int.tryParse(qtyCtrl.text.trim()) ?? 0;
      final p =
          double.tryParse(
            priceCtrl.text.trim().replaceAll(RegExp(r'[^0-9.]'), ''),
          ) ??
          0;
      totalPreviewVN.value = q * p;
    }

    qtyCtrl.addListener(updateTotalPreview);
    priceCtrl.addListener(updateTotalPreview);
    updateTotalPreview();

    final result = await showDialog<FacilityReceiptModel?>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 15, 12, 13),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withOpacity(0.08),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.borderColor(ctx),
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Remix.archive_drawer_line,
                        size: 18,
                        color: Color(0xFF0D9488),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('facility_receive_goods_title'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          Text(
                            AppHelper.translate('facility_receive_goods_sub'),
                            style: TextStyle(
                              fontSize: 11.2,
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
                        size: 19,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),

              // Form Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Step 1: Mode Toggle
                      ValueListenableBuilder<String>(
                        valueListenable: modeVN,
                        builder: (_, mode, __) => Row(
                          children: [
                            Expanded(
                              child: _modeTab(
                                ctx: ctx,
                                selected: mode == 'new_asset',
                                icon: Remix.add_line,
                                label: AppHelper.translate(
                                  'facility_receipt_mode_new',
                                ),
                                onTap: () => modeVN.value = 'new_asset',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _modeTab(
                                ctx: ctx,
                                selected: mode == 'restock',
                                icon: Remix.box_3_line,
                                label: AppHelper.translate(
                                  'facility_receipt_mode_restock',
                                ),
                                onTap: () => modeVN.value = 'restock',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Semester & Date Section
                      FacilitySemesterSectionPicker(
                        controller: controller,
                        dateVN: dateVN,
                        academicYearVN: ayVN,
                        semesterVN: semVN,
                        accentColor: const Color(0xFF0D9488),
                      ),
                      const SizedBox(height: 14),

                      // Step 2: Core Asset Fields
                      ValueListenableBuilder<String>(
                        valueListenable: modeVN,
                        builder: (_, mode, __) {
                          if (mode == 'restock') {
                            final activeAssets = controller.assets
                                .where((a) => a.status != 'disposed')
                                .toList();
                            return ValueListenableBuilder<FacilityAssetModel?>(
                              valueListenable: selectedRestockVN,
                              builder: (_, selAsset, __) {
                                final validSel =
                                    activeAssets.any(
                                      (a) => a.id == selAsset?.id,
                                    )
                                    ? activeAssets.firstWhere(
                                        (a) => a.id == selAsset?.id,
                                      )
                                    : null;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DropdownButtonFormField<FacilityAssetModel>(
                                      value: validSel,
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
                                                '${a.name} (${a.assetCode} • ${a.quantity} ${a.effectiveUnit})',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.2,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (a) {
                                        selectedRestockVN.value = a;
                                        if (a != null) {
                                          unitVN.value = a.effectiveUnit;
                                          if (a.fundingSource.isNotEmpty) {
                                            fundingVN.value = a.fundingSource;
                                          }
                                          if (a.acquisitionPrice > 0) {
                                            priceCtrl.text = a.acquisitionPrice
                                                .toInt()
                                                .toString();
                                          }
                                        }
                                      },
                                    ),
                                    if (validSel != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          '${AppHelper.translate("facility_location")}: ${validSel.locationName}  •  ${AppHelper.translate("facility_current_stock")}: ${validSel.quantity} ${validSel.effectiveUnit}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSub(ctx),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            );
                          }

                          // New Asset Core Fields
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: nameCtrl,
                                decoration: facilityModalInputDeco(
                                  ctx,
                                  '${AppHelper.translate("facility_asset_name")} *',
                                ),
                              ),
                              const SizedBox(height: 10),
                              // Category + Inline Quick Add
                              Obx(() {
                                final cats = controller.categories.toList();
                                return ValueListenableBuilder<String>(
                                  valueListenable: catIdVN,
                                  builder: (_, curCatId, __) {
                                    final safeVal =
                                        cats.any((c) => c.id == curCatId)
                                        ? curCatId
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
                                                'facility_category_label',
                                              ),
                                            ),
                                            items: [
                                              DropdownMenuItem(
                                                value: '',
                                                child: Text(
                                                  AppHelper.translate(
                                                    'facility_uncategorized',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 12.2,
                                                    color: AppTheme.textSub(
                                                      ctx,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              ...cats.map(
                                                (c) => DropdownMenuItem(
                                                  value: c.id,
                                                  child: Text(
                                                    '${c.name} (${c.code})',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12.2,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (v) {
                                              catIdVN.value = v ?? '';
                                            },
                                          ),
                                        ),
                                        if (onQuickAddCategory != null) ...[
                                          const SizedBox(width: 6),
                                          _inlineAddBtn(
                                            ctx: ctx,
                                            tooltip: AppHelper.translate(
                                              'facility_add_category',
                                            ),
                                            onTap: () async {
                                              final created =
                                                  await onQuickAddCategory();
                                              if (created != null) {
                                                catIdVN.value = created.id;
                                              }
                                            },
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                );
                              }),
                              const SizedBox(height: 10),
                              TextField(
                                controller: locationCtrl,
                                decoration: facilityModalInputDeco(
                                  ctx,
                                  '${AppHelper.translate("facility_location")} *',
                                ),
                              ),
                              FacilityRoomQuickChips(
                                controller: controller,
                                locationCtrl: locationCtrl,
                                onQuickAddRoom: onQuickAddRoom == null
                                    ? null
                                    : () async {
                                        final created = await onQuickAddRoom();
                                        if (created != null) {
                                          locationCtrl.text = created.name;
                                        }
                                      },
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 11),
                      // Qty + Unit
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration: facilityModalInputDeco(
                                ctx,
                                '${AppHelper.translate("facility_received_qty")} *',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: unitVN,
                              builder: (_, curUnit, __) {
                                final opts =
                                    FacilitySemesterHelper.standardUnits
                                        .contains(curUnit)
                                    ? FacilitySemesterHelper.standardUnits
                                    : [
                                        curUnit,
                                        ...FacilitySemesterHelper.standardUnits,
                                      ];
                                return DropdownButtonFormField<String>(
                                  value: curUnit,
                                  isExpanded: true,
                                  decoration: facilityModalInputDeco(
                                    ctx,
                                    AppHelper.translate('facility_unit_label'),
                                  ),
                                  items: opts
                                      .map(
                                        (u) => DropdownMenuItem(
                                          value: u,
                                          child: Text(
                                            u,
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                            ),
                                          ),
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
                      const SizedBox(height: 10),

                      // Unit Price + Total Preview
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: priceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_price'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<double>(
                              valueListenable: totalPreviewVN,
                              builder: (_, tot, __) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF23C16B)
                                      .withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFF23C16B)
                                        .withOpacity(0.28),
                                    width: 0.85,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate(
                                        'facility_total_value',
                                      ),
                                      style: TextStyle(
                                        fontSize: 9.8,
                                        color: AppTheme.textSub(ctx),
                                      ),
                                    ),
                                    Text(
                                      controller.formatRupiah(tot),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF16A34A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Funding Source + Inline Quick Add
                      Obx(() {
                        final sources = controller.fundingSources.toList();
                        return ValueListenableBuilder<String>(
                          valueListenable: fundingVN,
                          builder: (_, curFund, __) {
                            final safeFund =
                                sources.any((s) => s.code == curFund)
                                ? curFund
                                : '';
                            return Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: safeFund,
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
                                  _inlineAddBtn(
                                    ctx: ctx,
                                    tooltip: AppHelper.translate(
                                      'facility_add_funding_source',
                                    ),
                                    onTap: () async {
                                      final created = await onQuickAddFunding();
                                      if (created != null) {
                                        fundingVN.value = created.code;
                                      }
                                    },
                                  ),
                                ],
                              ],
                            );
                          },
                        );
                      }),
                      const SizedBox(height: 12),

                      // Step 3: Collapsible Optional Details & Photos
                      ValueListenableBuilder<bool>(
                        valueListenable: showAdvancedVN,
                        builder: (_, expanded, __) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => showAdvancedVN.value = !expanded,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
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
                                      Remix.file_list_3_line,
                                      size: 15,
                                      color: AppTheme.textSub(ctx),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        AppHelper.translate(
                                          'facility_optional_details_toggle',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textMain(ctx),
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      expanded
                                          ? Remix.arrow_down_s_line
                                          : Remix.arrow_right_s_line,
                                      size: 16,
                                      color: AppTheme.textSub(ctx),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (expanded) ...[
                              const SizedBox(height: 10),
                              ValueListenableBuilder<String>(
                                valueListenable: modeVN,
                                builder: (_, mode, __) {
                                  if (mode != 'new_asset') {
                                    return const SizedBox.shrink();
                                  }
                                  return Column(
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: assetCodeCtrl,
                                              decoration:
                                                  facilityModalInputDeco(
                                                    ctx,
                                                    AppHelper.translate(
                                                      'facility_qr_code_field',
                                                    ),
                                                    hint: AppHelper.translate(
                                                      'facility_auto_generated_hint',
                                                    ),
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: itemCodeCtrl,
                                              decoration: facilityModalInputDeco(
                                                ctx,
                                                AppHelper.translate(
                                                  'facility_item_code_field',
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 9),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: brandCtrl,
                                              decoration:
                                                  facilityModalInputDeco(
                                                    ctx,
                                                    AppHelper.translate(
                                                      'facility_brand_model',
                                                    ),
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: serialCtrl,
                                              decoration:
                                                  facilityModalInputDeco(
                                                    ctx,
                                                    AppHelper.translate(
                                                      'facility_serial_number',
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 9),
                                      TextField(
                                        controller: nupCtrl,
                                        decoration: facilityModalInputDeco(
                                          ctx,
                                          AppHelper.translate(
                                            'facility_nup_label',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                    ],
                                  );
                                },
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: bastCtrl,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        AppHelper.translate(
                                          'facility_bast_number',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: supplierCtrl,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        AppHelper.translate(
                                          'facility_supplier_name',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: receiverCtrl,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        AppHelper.translate(
                                          'facility_receiver_name',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: damagedQtyCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: facilityModalInputDeco(
                                        ctx,
                                        AppHelper.translate(
                                          'facility_damaged_on_arrival',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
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
                                title: AppHelper.translate(
                                  'facility_receipt_photos',
                                ),
                                subtitle: AppHelper.translate(
                                  'facility_receipt_photos_hint',
                                ),
                                accentColor: const Color(0xFF0D9488),
                                showPrimaryBadge: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: AppTheme.borderColor(ctx),
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(AppHelper.translate('cancel')),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: controller.isSaving.value
                            ? null
                            : () async {
                                final qty =
                                    int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                final dmgQty =
                                    int.tryParse(damagedQtyCtrl.text.trim()) ??
                                    0;
                                final price =
                                    double.tryParse(
                                      priceCtrl.text.trim().replaceAll(
                                        RegExp(r'[^0-9.]'),
                                        '',
                                      ),
                                    ) ??
                                    0.0;
                                final matchedCat = controller.categories
                                    .firstWhereOrNull(
                                      (c) => c.id == catIdVN.value,
                                    );

                                final saved = await controller.receiveGoods(
                                  context: ctx,
                                  receiptMode: modeVN.value,
                                  targetAssetForRestock:
                                      selectedRestockVN.value,
                                  academicYear: ayVN.value,
                                  semester: semVN.value,
                                  receivedAtMs:
                                      dateVN.value.millisecondsSinceEpoch,
                                  bastNumber: bastCtrl.text,
                                  fundingSource: fundingVN.value,
                                  supplierName: supplierCtrl.text,
                                  receiverName: receiverCtrl.text,
                                  assetCode: assetCodeCtrl.text,
                                  itemCode: itemCodeCtrl.text,
                                  nup: nupCtrl.text,
                                  name: nameCtrl.text,
                                  brandModel: brandCtrl.text,
                                  serialNumber: serialCtrl.text,
                                  categoryId: matchedCat?.id ?? '',
                                  categoryName: matchedCat?.name ?? '',
                                  locationName: locationCtrl.text,
                                  receivedQty: qty,
                                  damagedOnArrivalQty: dmgQty,
                                  unit: unitVN.value,
                                  unitPrice: price,
                                  notes: notesCtrl.text,
                                  evidencePhotos: pickedFilesVN.value,
                                );
                                if (saved != null && ctx.mounted) {
                                  Navigator.pop(ctx, saved);
                                }
                              },
                        icon: controller.isSaving.value
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Remix.save_line, size: 16),
                        label: Text(
                          AppHelper.translate('facility_save_receipt_btn'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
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

    modeVN.dispose();
    selectedRestockVN.dispose();
    dateVN.dispose();
    ayVN.dispose();
    semVN.dispose();
    catIdVN.dispose();
    fundingVN.dispose();
    unitVN.dispose();
    showAdvancedVN.dispose();
    existingUrlsVN.dispose();
    pickedFilesVN.dispose();
    totalPreviewVN.dispose();
    nameCtrl.dispose();
    locationCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    assetCodeCtrl.dispose();
    itemCodeCtrl.dispose();
    nupCtrl.dispose();
    brandCtrl.dispose();
    serialCtrl.dispose();
    bastCtrl.dispose();
    supplierCtrl.dispose();
    receiverCtrl.dispose();
    damagedQtyCtrl.dispose();
    notesCtrl.dispose();
    return result;
  }

  static Widget _modeTab({
    required BuildContext ctx,
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0D9488) : AppTheme.subtleBg(ctx),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? const Color(0xFF0D9488)
                : AppTheme.borderColor(ctx),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? Colors.white : AppTheme.textSub(ctx),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.textMain(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _inlineAddBtn({
    required BuildContext ctx,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF5B8DEF).withOpacity(0.11),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF5B8DEF).withOpacity(0.35),
              width: 0.9,
            ),
          ),
          child: const Icon(Remix.add_line, size: 18, color: Color(0xFF5B8DEF)),
        ),
      ),
    );
  }
}

/// ============================================================================
/// 2. DETAIL & AKSI ASET HUB (Kartu Barang Lengkap + Grid Aksi Jelas)
/// ============================================================================
class FacilityAssetDetailDialog {
  static Future<void> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    required FacilityAssetModel asset,
    required VoidCallback onRestock,
    required VoidCallback onBorrow,
    required VoidCallback onTransfer,
    required VoidCallback onMaintenance,
    required VoidCallback onDamage,
    required VoidCallback onEdit,
    required VoidCallback onDispose,
    required VoidCallback onQr,
    required VoidCallback onDelete,
  }) async {
    final tabVN = ValueNotifier<int>(0);
    final assetReceipts = controller.receipts
        .where((r) => !r.isReverted && r.assetId == asset.id)
        .toList();
    final assetLogs = controller.logs
        .where((l) => l.assetId == asset.id)
        .toList();
    final room = controller.findRoomByName(asset.locationName);
    final bool isDisposed = asset.status == 'disposed';

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                decoration: BoxDecoration(
                  color: AppTheme.subtleBg(ctx),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.borderColor(ctx),
                      width: 0.85,
                    ),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FacilityAssetThumbnail(
                      imageUrls: asset.allImageUrls,
                      fallbackInitial: asset.name.isNotEmpty
                          ? asset.name[0].toUpperCase()
                          : 'A',
                      title: asset.name,
                      subtitle: '${asset.assetCode} • ${asset.locationName}',
                      size: 58,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asset.name,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${asset.assetCode}  •  ${asset.locationName}',
                            style: TextStyle(
                              fontSize: 11.8,
                              color: AppTheme.textSub(ctx),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: [
                              _miniBadge(
                                '${AppHelper.translate("facility_status_available")}: ${asset.availableQty}/${asset.quantity} ${asset.effectiveUnit}',
                                const Color(0xFF23C16B),
                              ),
                              if (asset.borrowedQty > 0)
                                _miniBadge(
                                  '${AppHelper.translate("facility_status_borrowed")}: ${asset.borrowedQty}',
                                  const Color(0xFF5B8DEF),
                                ),
                              if (asset.maintenanceQty > 0)
                                _miniBadge(
                                  '${AppHelper.translate("facility_status_maintenance")}: ${asset.maintenanceQty}',
                                  const Color(0xFFF59E0B),
                                ),
                              if (asset.totalDamagedOrLostQty > 0)
                                _miniBadge(
                                  '${AppHelper.translate("facility_damaged_short")}: ${asset.totalDamagedOrLostQty}',
                                  const Color(0xFFE56A63),
                                ),
                              _miniBadge(
                                controller.formatSemesterLabel(
                                  asset.effectiveAcademicYear,
                                  asset.effectiveSemester,
                                  shortLabel: true,
                                ),
                                const Color(0xFF0D9488),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Remix.close_line,
                        size: 19,
                        color: AppTheme.textSub(ctx),
                      ),
                    ),
                  ],
                ),
              ),

              // Quick Action Grid
              if (!isDisposed)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: AppTheme.borderColor(ctx),
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('facility_quick_actions'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSub(ctx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          if (asset.availableQty > 0)
                            _actionBtn(
                              icon: Remix.hand_coin_line,
                              label: AppHelper.translate('facility_borrow_btn'),
                              color: const Color(0xFF5B8DEF),
                              onTap: () {
                                Navigator.pop(ctx);
                                onBorrow();
                              },
                            ),
                          _actionBtn(
                            icon: Remix.archive_drawer_line,
                            label: AppHelper.translate('facility_restock_btn'),
                            color: const Color(0xFF0D9488),
                            onTap: () {
                              Navigator.pop(ctx);
                              onRestock();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.arrow_left_right_line,
                            label: AppHelper.translate('facility_transfer_btn'),
                            color: const Color(0xFF8B5CF6),
                            onTap: () {
                              Navigator.pop(ctx);
                              onTransfer();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.tools_line,
                            label: AppHelper.translate('facility_service_btn'),
                            color: const Color(0xFFF59E0B),
                            onTap: () {
                              Navigator.pop(ctx);
                              onMaintenance();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.error_warning_line,
                            label: AppHelper.translate('facility_damage_btn'),
                            color: const Color(0xFFE56A63),
                            onTap: () {
                              Navigator.pop(ctx);
                              onDamage();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.edit_line,
                            label: AppHelper.translate('edit'),
                            color: const Color(0xFF475569),
                            onTap: () {
                              Navigator.pop(ctx);
                              onEdit();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.qr_code_line,
                            label: AppHelper.translate('facility_qr_label'),
                            color: const Color(0xFF23C16B),
                            onTap: () {
                              Navigator.pop(ctx);
                              onQr();
                            },
                          ),
                          _actionBtn(
                            icon: Remix.delete_bin_6_line,
                            label: AppHelper.translate('facility_dispose_btn'),
                            color: const Color(0xFFDC2626),
                            onTap: () {
                              Navigator.pop(ctx);
                              onDispose();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // Sub-tabs: Info & History
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: ValueListenableBuilder<int>(
                  valueListenable: tabVN,
                  builder: (_, curTab, __) => Row(
                    children: [
                      _detailTabPill(
                        ctx: ctx,
                        selected: curTab == 0,
                        label: AppHelper.translate('facility_detail_tab_info'),
                        onTap: () => tabVN.value = 0,
                      ),
                      const SizedBox(width: 8),
                      _detailTabPill(
                        ctx: ctx,
                        selected: curTab == 1,
                        label:
                            '${AppHelper.translate("facility_detail_tab_history")} (${assetLogs.length + assetReceipts.length})',
                        onTap: () => tabVN.value = 1,
                      ),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFE56A63),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onDelete();
                        },
                        icon: const Icon(Remix.delete_bin_6_line, size: 14),
                        label: Text(
                          AppHelper.translate('delete'),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tab Content
              Flexible(
                child: ValueListenableBuilder<int>(
                  valueListenable: tabVN,
                  builder: (_, curTab, __) {
                    if (curTab == 0) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_qr_code_field'),
                              asset.assetCode,
                            ),
                            if (asset.itemCode.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_item_code_field'),
                                asset.itemCode,
                              ),
                            if (asset.nup.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_nup_label'),
                                asset.nup,
                              ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_category_label'),
                              asset.categoryName.isNotEmpty
                                  ? asset.categoryName
                                  : AppHelper.translate(
                                      'facility_uncategorized',
                                    ),
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_location'),
                              room != null && room.picName.isNotEmpty
                                  ? '${asset.locationName} (${AppHelper.translate("facility_pic_label")}: ${room.picName})'
                                  : asset.locationName,
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_semester_label'),
                              controller.formatSemesterLabel(
                                asset.effectiveAcademicYear,
                                asset.effectiveSemester,
                              ),
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_received_date'),
                              asset.receivedAtMs > 0
                                  ? DateFormat('dd MMM yyyy').format(
                                      DateTime.fromMillisecondsSinceEpoch(
                                        asset.receivedAtMs,
                                      ),
                                    )
                                  : '${asset.acquisitionYear}',
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_funding_source'),
                              controller.fundingLabel(asset.fundingSource),
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_price'),
                              '${controller.formatRupiah(asset.acquisitionPrice)} / ${asset.effectiveUnit}',
                            ),
                            _infoRow(
                              ctx,
                              AppHelper.translate('facility_total_value'),
                              controller.formatRupiah(
                                asset.acquisitionPrice * asset.quantity,
                              ),
                            ),
                            if (asset.brandModel.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_brand_model'),
                                asset.brandModel,
                              ),
                            if (asset.serialNumber.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_serial_number'),
                                asset.serialNumber,
                              ),
                            if (asset.bastNumber.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_bast_number'),
                                asset.bastNumber,
                              ),
                            if (asset.supplierName.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('facility_supplier_name'),
                                asset.supplierName,
                              ),
                            if (asset.notes.isNotEmpty)
                              _infoRow(
                                ctx,
                                AppHelper.translate('notes'),
                                asset.notes,
                              ),
                            if (asset.allImageUrls.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              FacilityEvidencePhotoStrip(
                                imageUrls: asset.allImageUrls,
                                label: AppHelper.translate(
                                  'facility_asset_photos',
                                ),
                                lightboxTitle: asset.name,
                                lightboxSubtitle: asset.assetCode,
                              ),
                            ],
                          ],
                        ),
                      );
                    }

                    // History Tab
                    if (assetLogs.isEmpty && assetReceipts.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            AppHelper.translate('facility_empty_logs'),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSub(ctx),
                            ),
                          ),
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      children: [
                        for (final lg in assetLogs)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.borderColor(ctx),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _miniBadge(
                                      controller.actionTypeLabel(lg.actionType),
                                      const Color(0xFF5B8DEF),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      lg.timestampMs > 0
                                          ? DateFormat(
                                              'dd MMM yyyy, HH:mm',
                                            ).format(
                                              DateTime.fromMillisecondsSinceEpoch(
                                                lg.timestampMs,
                                              ),
                                            )
                                          : '-',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppTheme.textSub(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                                if (lg.notes.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    lg.notes,
                                    style: TextStyle(
                                      fontSize: 11.8,
                                      color: AppTheme.textMain(ctx),
                                    ),
                                  ),
                                ],
                                if (lg.actorName.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    '${AppHelper.translate("recorded_by")}: ${lg.actorName}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: AppTheme.textSub(ctx),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    tabVN.dispose();
  }

  static Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.3,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  static Widget _actionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: color.withOpacity(0.28), width: 0.85),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _detailTabPill({
    required BuildContext ctx,
    required bool selected,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5B8DEF) : AppTheme.subtleBg(ctx),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textSub(ctx),
          ),
        ),
      ),
    );
  }

  static Widget _infoRow(BuildContext ctx, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppTheme.borderColor(ctx).withOpacity(0.6),
            width: 0.7,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 145,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.8, color: AppTheme.textSub(ctx)),
            ),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '-' : value,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMain(ctx),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// 3. MASTER RUANGAN & PJ RUANGAN FORM DIALOG
/// ============================================================================
class FacilityRoomFormDialog {
  static Future<FacilityRoomModel?> show({
    required BuildContext context,
    required SchoolFacilityController controller,
    FacilityRoomModel? existing,
  }) async {
    controller.ensureSchoolUsersLoaded();
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final bldgCtrl = TextEditingController(text: existing?.buildingName ?? '');
    final picNameCtrl = TextEditingController(text: existing?.picName ?? '');
    final picNipCtrl = TextEditingController(text: existing?.picNip ?? '');
    final capCtrl = TextEditingController(
      text: existing != null && existing.capacity > 0
          ? '${existing.capacity}'
          : '',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final roomTypeVN = ValueNotifier<String>(existing?.roomType ?? 'classroom');
    final condVN = ValueNotifier<String>(existing?.condition ?? 'good');
    final picUidVN = ValueNotifier<String>(existing?.picUserId ?? '');

    final result = await showDialog<FacilityRoomModel?>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 650),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Remix.building_2_line,
                      size: 19,
                      color: Color(0xFF5B8DEF),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        existing == null
                            ? AppHelper.translate('facility_add_room')
                            : AppHelper.translate('facility_edit_room'),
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
                      Row(
                        children: [
                          SizedBox(
                            width: 135,
                            child: TextField(
                              controller: codeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: facilityModalInputDeco(
                                ctx,
                                '${AppHelper.translate("facility_room_code")} *',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: nameCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                '${AppHelper.translate("facility_room_name")} *',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: bldgCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_building_name'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: roomTypeVN,
                              builder: (_, val, __) =>
                                  DropdownButtonFormField<String>(
                                    value: val,
                                    isExpanded: true,
                                    decoration: facilityModalInputDeco(
                                      ctx,
                                      AppHelper.translate('facility_room_type'),
                                    ),
                                    items:
                                        const [
                                              'classroom',
                                              'lab',
                                              'office',
                                              'library',
                                              'warehouse',
                                              'other',
                                            ]
                                            .map(
                                              (t) => DropdownMenuItem(
                                                value: t,
                                                child: Text(
                                                  controller.roomTypeLabel(t),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.2,
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (v) {
                                      if (v != null) roomTypeVN.value = v;
                                    },
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Obx(() {
                        final users = controller.schoolUsers
                            .where((u) => (u.name ?? '').trim().isNotEmpty)
                            .toList();
                        if (users.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DropdownButtonFormField<String>(
                            value: users.any((u) => u.id == picUidVN.value)
                                ? picUidVN.value
                                : null,
                            isExpanded: true,
                            decoration: facilityModalInputDeco(
                              ctx,
                              AppHelper.translate('facility_room_pic_select'),
                            ),
                            items: users
                                .map(
                                  (u) => DropdownMenuItem(
                                    value: u.id,
                                    child: Text(
                                      u.name ?? '-',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.2),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (uid) {
                              if (uid == null) return;
                              picUidVN.value = uid;
                              final matched = users.firstWhereOrNull(
                                (u) => u.id == uid,
                              );
                              if (matched != null) {
                                picNameCtrl.text = matched.name ?? '';
                              }
                            },
                          ),
                        );
                      }),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: picNameCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_pic_label'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: picNipCtrl,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_pic_nip'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: capCtrl,
                              keyboardType: TextInputType.number,
                              decoration: facilityModalInputDeco(
                                ctx,
                                AppHelper.translate('facility_room_capacity'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<String>(
                              valueListenable: condVN,
                              builder: (_, val, __) =>
                                  DropdownButtonFormField<String>(
                                    value: val,
                                    isExpanded: true,
                                    decoration: facilityModalInputDeco(
                                      ctx,
                                      AppHelper.translate('facility_condition'),
                                    ),
                                    items:
                                        const [
                                              'good',
                                              'minor_damage',
                                              'heavy_damage',
                                            ]
                                            .map(
                                              (c) => DropdownMenuItem(
                                                value: c,
                                                child: Text(
                                                  controller.conditionLabel(c),
                                                  style: const TextStyle(
                                                    fontSize: 12.2,
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (v) {
                                      if (v != null) condVN.value = v;
                                    },
                                  ),
                            ),
                          ),
                        ],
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
                                if (codeCtrl.text.trim().isEmpty ||
                                    nameCtrl.text.trim().isEmpty) {
                                  AppSnackbar.error(
                                    ctx,
                                    AppHelper.translate('fill_required_field'),
                                  );
                                  return;
                                }
                                final saved = await controller.saveRoom(
                                  context: ctx,
                                  existing: existing,
                                  code: codeCtrl.text,
                                  name: nameCtrl.text,
                                  buildingName: bldgCtrl.text,
                                  roomType: roomTypeVN.value,
                                  picUserId: picUidVN.value,
                                  picName: picNameCtrl.text,
                                  picNip: picNipCtrl.text,
                                  capacity:
                                      int.tryParse(capCtrl.text.trim()) ?? 0,
                                  condition: condVN.value,
                                  notes: notesCtrl.text,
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

    codeCtrl.dispose();
    nameCtrl.dispose();
    bldgCtrl.dispose();
    picNameCtrl.dispose();
    picNipCtrl.dispose();
    capCtrl.dispose();
    notesCtrl.dispose();
    roomTypeVN.dispose();
    condVN.dispose();
    picUidVN.dispose();
    return result;
  }
}
