import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/student_point_form_controller.dart';

/// Halaman Khusus Form Input & Edit Pemberian Poin Siswa (`StudentPointFormScreen`).
///
/// Dapat dipanggil dari halaman mana pun (`StudentPointRecapScreen`, `InstitutionAttendanceRecapScreen`,
/// `CustomAttendanceRecapScreen`, `StudentPermissionScreen`, dll.) menggunakan `Navigator.push`.
/// Mendukung:
/// - **Poin Positif (`+` Reward / Prestasi)** & **Poin Negatif (`-` Sanksi / Pelanggaran)**
/// - **Tipe Poin Dinamis (`StudentPointType` Enum)**: Prestasi, Sanksi, Kehadiran, Akademik, Ekskul, Lomba, Kustom
/// - **Preset Cepat** dengan pengisian otomatis judul & nominal poin
/// - **Pemilihan Multi-Siswa Lintas Kelas** dengan Smart Lazy Load & **Scan Barcode/QR Kartu Siswa**
/// - Tipografi bersih dan ringan (`FontWeight.w400`–`w600`).
class StudentPointFormScreen extends StatefulWidget {
  final StudentPointDirection initialDirection;
  final StudentPointType? initialType;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final StudentPointModel? existingPointRecord;

  const StudentPointFormScreen({
    super.key,
    this.initialDirection = StudentPointDirection.positive,
    this.initialType,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPointRecord,
  });

  @override
  State<StudentPointFormScreen> createState() => _StudentPointFormScreenState();
}

class _StudentPointFormScreenState extends State<StudentPointFormScreen> {
  late final StudentPointFormController controller;
  late final String _controllerTag;
  bool _hasPopped = false;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPositive = const Color(0xFF10B981);
  final Color _colorNegative = const Color(0xFFE11D48);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _controllerTag = 'student_point_form_${DateTime.now().microsecondsSinceEpoch}_$hashCode';
    controller = Get.put(
      StudentPointFormController(
        context: context,
        initialDirection: widget.initialDirection,
        initialType: widget.initialType,
        initialClassId: widget.initialClassId,
        initialDate: widget.initialDate,
        preselectedStudentId: widget.preselectedStudentId,
        existingPointRecord: widget.existingPointRecord,
      ),
      tag: _controllerTag,
    );
  }

  void _safePop([bool result = false]) {
    if (_hasPopped || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (Navigator.of(context).canPop()) {
      _hasPopped = true;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result);
    }
  }

  @override
  void dispose() {
    final tag = _controllerTag;
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudentPointFormController>(tag: tag)) {
        Get.delete<StudentPointFormController>(tag: tag, force: true);
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      controller.setDate(picked);
    }
  }

  Future<void> _onSubmit() async {
    final ok = await controller.savePointRecord();
    if (ok && mounted) {
      _safePop(true);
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
          onPressed: () => _safePop(false),
        ),
        title: Text(
          controller.isEditMode ? AppHelper.translate('edit_student_point_form_title') : AppHelper.translate('add_manual_reward_or_sanction_title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
      ),
      bottomNavigationBar: Obx(() {
        if (controller.isLoading.value) return const SizedBox.shrink();
        final isPos = controller.selectedDirection.value == StudentPointDirection.positive;
        final accentColor = isPos ? _colorPositive : _colorNegative;
        final selCount = controller.selectedStudentIds.length;

        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 24,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: _cardBg,
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "$selCount ${AppHelper.translate('students')} ${AppHelper.translate('selected')}",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          Text(
                            "${controller.selectedType.value.label} • ${DateFormat('dd MMM yyyy').format(controller.selectedDate.value)}",
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w400,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    DynamicButton(
                      onTap: controller.isSaving.value ? null : _onSubmit,
                      backgroundColor: accentColor,
                      borderRadius: BorderRadius.circular(10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      builder: (_) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPos ? Remix.award_line : Remix.shield_user_line,
                            size: 15,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            controller.isSaving.value ? AppHelper.translate('saving') : "${AppHelper.translate('save')} ($selCount)",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
        );
      }),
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

                final isPos = controller.selectedDirection.value == StudentPointDirection.positive;
                final accentColor = isPos ? _colorPositive : _colorNegative;
                final presets = isPos ? StudentPointFormController.positivePresets : StudentPointFormController.negativePresets;

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 16 : 24,
                    18,
                    isMobile ? 16 : 24,
                    32,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Pilih Arah Poin: Positif (+) vs Negatif (-)
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => controller.setDirection(
                                StudentPointDirection.positive,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isPos ? _colorPositive : _scaffoldBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isPos ? _colorPositive : _borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Remix.award_line,
                                      size: 15,
                                      color: isPos ? Colors.white : _textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        AppHelper.translate(
                                          'positive_reward_achievement_tab',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: isPos ? FontWeight.w600 : FontWeight.w500,
                                          color: isPos ? Colors.white : _textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () => controller.setDirection(
                                StudentPointDirection.negative,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !isPos ? _colorNegative : _scaffoldBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: !isPos ? _colorNegative : _borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Remix.error_warning_line,
                                      size: 15,
                                      color: !isPos ? Colors.white : _textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        AppHelper.translate(
                                          'negative_sanction_violation_tab',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: !isPos ? FontWeight.w600 : FontWeight.w500,
                                          color: !isPos ? Colors.white : _textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 2. Pilih Tanggal & Tipe Poin (`StudentPointType` Enum)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppHelper.translate('point_type_category_label'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: _textSecondary,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5.5,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _borderColor, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.calendar_line,
                                    size: 13.5,
                                    color: _primarySoft,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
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
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: StudentPointType.values.map((ptType) {
                          final selected = controller.selectedType.value == ptType;
                          return InkWell(
                            onTap: () => controller.setPointType(ptType),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected ? _primarySoft.withOpacity(0.55) : _borderColor,
                                ),
                              ),
                              child: Text(
                                ptType.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                                  color: selected ? _primarySoft : _textPrimary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // 3. Preset Cepat
                      Text(
                        AppHelper.translate('quick_point_presets_label'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: presets.map((p) {
                          final key = p['labelKey'] as String;
                          final label = AppHelper.translate(key);
                          final pts = (p['points'] as num).toDouble();
                          final isPresetSelected = controller.selectedPresetKey.value == key;
                          return InkWell(
                            onTap: () => controller.applyPreset(p),
                            borderRadius: BorderRadius.circular(8),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isPresetSelected ? accentColor : _scaffoldBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isPresetSelected ? accentColor : _borderColor,
                                ),
                              ),
                              child: Text(
                                "$label (${isPos ? '+' : '-'}${pts.toStringAsFixed(0)})",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isPresetSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isPresetSelected ? Colors.white : accentColor,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // 4. Input Judul, Nominal Poin & Keterangan Alasan
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: controller.titleController,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _textPrimary,
                              ),
                              decoration: InputDecoration(
                                labelText: AppHelper.translate('point_title_label'),
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  color: _textSecondary,
                                ),
                                isDense: true,
                                filled: true,
                                fillColor: _scaffoldBg,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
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
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: controller.pointsController,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]'),
                                ),
                              ],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: accentColor,
                              ),
                              decoration: InputDecoration(
                                labelText: AppHelper.translate('points_short'),
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  color: accentColor,
                                ),
                                prefixText: isPos ? '+' : '-',
                                isDense: true,
                                filled: true,
                                fillColor: _scaffoldBg,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  borderSide: BorderSide(
                                    color: accentColor.withOpacity(0.45),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  borderSide: BorderSide(
                                    color: accentColor.withOpacity(0.45),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: controller.reasonController,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: _textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: AppHelper.translate('reason_or_note_label'),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            color: _textSecondary,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: _scaffoldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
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
                      const SizedBox(height: 18),
                      Divider(height: 1, color: _borderColor),
                      const SizedBox(height: 14),

                      // 5. Pilih Siswa (Filter Kelas + Scan Barcode + Smart Lazy Load)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "${AppHelper.translate('select_students')} (${controller.selectedStudentIds.length})",
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                          if (!controller.isEditMode && controller.filteredStudents.isNotEmpty) ...[
                            InkWell(
                              onTap: controller.selectAllFilteredStudents,
                              borderRadius: BorderRadius.circular(7),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                child: Text(
                                  AppHelper.translate('select_all'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _primarySoft,
                                  ),
                                ),
                              ),
                            ),
                            if (controller.selectedStudentIds.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: controller.clearSelectedStudents,
                                borderRadius: BorderRadius.circular(7),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    AppHelper.translate('clear_all'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _colorNegative,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 6),
                          ],
                          InkWell(
                            onTap: controller.toggleBarcodeScanner,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5.5,
                              ),
                              decoration: BoxDecoration(
                                color: _primarySoft.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _primarySoft.withOpacity(0.24),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.qr_scan_2_line,
                                    size: 13.5,
                                    color: _primarySoft,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    controller.isBarcodeScannerOpen.value
                                        ? AppHelper.translate(
                                            'close_scanner_btn',
                                          )
                                        : AppHelper.translate(
                                            'scan_student_id_btn',
                                          ),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: _primarySoft,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Panel Barcode Scanner
                      if (controller.isBarcodeScannerOpen.value) ...[
                        const SizedBox(height: 10),
                        _buildBarcodeScannerPanel(),
                      ],

                      // Chip Siswa yang Sudah Dipilih
                      if (controller.selectedStudentIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: controller.selectedStudentIds.map((uid) {
                            final stName = controller.selectedStudentNamesMap[uid] ?? uid;
                            final stClass = controller.selectedStudentClassesMap[uid] ?? '';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: _borderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    stClass.isNotEmpty && stClass != '-' ? "$stName ($stClass)" : stName,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  if (!controller.isEditMode) ...[
                                    const SizedBox(width: 4),
                                    InkWell(
                                      onTap: () => controller.removeSelectedStudent(uid),
                                      child: Icon(
                                        Remix.close_line,
                                        size: 13,
                                        color: accentColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Filter Kelas Strip
                      if (controller.availableClasses.isNotEmpty && !controller.isEditMode) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildClassChip(
                                label: AppHelper.translate('all_classes'),
                                active: controller.selectedClass.value == null,
                                onTap: () => controller.changeClass(null),
                              ),
                              const SizedBox(width: 6),
                              ...controller.availableClasses.map((
                                ClassroomModel cls,
                              ) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: _buildClassChip(
                                    label: cls.name ?? '-',
                                    active: controller.selectedClass.value?.id == cls.id,
                                    onTap: () => controller.changeClass(cls),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Pencarian Siswa
                      SizedBox(
                        height: 36,
                        child: TextField(
                          controller: controller.studentSearchController,
                          onChanged: controller.searchStudents,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: AppHelper.translate(
                              'search_student_name_nisn_or_class_hint',
                            ),
                            hintStyle: TextStyle(
                              fontSize: 11,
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
                      const SizedBox(height: 10),

                      // Daftar Siswa dengan Smart Lazy Load (Anti-Lag untuk Data Besar)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 320),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: _borderColor, width: 1),
                        ),
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (notif) {
                            if (notif.metrics.pixels >= notif.metrics.maxScrollExtent - 140) {
                              controller.loadMoreStudentsInPicker();
                            }
                            return false;
                          },
                          child: Obx(
                            () {
                              final visibleList = controller.displayedFilteredStudents.toList();
                              final totalFiltered = controller.filteredStudents.length;
                              final hasMore = totalFiltered > visibleList.length;
                              final selectedSet = controller.selectedStudentIds.toSet();
                              if (visibleList.isEmpty) {
                                return Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Center(
                                    child: Text(
                                      AppHelper.translate('no_student_found'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              return ListView.separated(
                                shrinkWrap: true,
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.all(8),
                                itemCount: visibleList.length + (hasMore ? 1 : 0),
                                separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                                itemBuilder: (_, idx) {
                                  if (idx >= visibleList.length) {
                                    return InkWell(
                                      onTap: controller.loadMoreStudentsInPicker,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        margin: const EdgeInsets.only(top: 4),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _cardBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Remix.arrow_down_circle_line,
                                              size: 14,
                                              color: _primarySoft,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              "${AppHelper.translate('load_more_data')} (${visibleList.length}/$totalFiltered)",
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: _primarySoft,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }

                                  final StudentAdmissionModel st = visibleList[idx];
                                  final uid = (st.userId ?? '').trim();
                                  final isSel = selectedSet.contains(uid);
                                  final clsName = controller.resolveStudentClassName(st);

                                  return InkWell(
                                    onTap: () => controller.toggleStudentSelection(st),
                                    borderRadius: BorderRadius.circular(7),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isSel ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                            size: 16,
                                            color: isSel ? accentColor : _textSecondary,
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              st.name ?? '-',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                                                color: _textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (clsName.isNotEmpty && clsName != '-')
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: _cardBg,
                                                borderRadius: BorderRadius.circular(5),
                                                border: Border.all(
                                                  color: _borderColor,
                                                ),
                                              ),
                                              child: Text(
                                                clsName,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w500,
                                                  color: _textSecondary,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClassChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: active ? _primarySoft : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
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

  Widget _buildBarcodeScannerPanel() {
    return Obx(() {
      final useCam = controller.isCameraScanMode.value;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor, width: 1),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _buildClassChip(
                      label: AppHelper.translate('camera'),
                      active: useCam,
                      onTap: () => controller.switchScannerHardwareMode(true),
                    ),
                    const SizedBox(width: 6),
                    _buildClassChip(
                      label: AppHelper.translate('laser_usb_scanner'),
                      active: !useCam,
                      onTap: () => controller.switchScannerHardwareMode(false),
                    ),
                  ],
                ),
                if (useCam)
                  InkWell(
                    onTap: controller.switchScannerCameraFacing,
                    borderRadius: BorderRadius.circular(7),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Remix.camera_switch_line,
                        size: 16,
                        color: _textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (useCam && controller.barcodeCameraController != null)
              Container(
                height: 155,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: MobileScanner(
                  controller: controller.barcodeCameraController!,
                  onDetect: (cap) {
                    if (cap.barcodes.isEmpty) return;
                    final code = cap.barcodes.first.rawValue;
                    if (code != null && code.trim().isNotEmpty) {
                      controller.processStudentBarcode(code);
                    }
                  },
                ),
              )
            else
              SizedBox(
                height: 38,
                child: TextField(
                  controller: controller.externalBarcodeController,
                  focusNode: controller.externalBarcodeFocus,
                  onSubmitted: controller.processStudentBarcode,
                  style: TextStyle(fontSize: 12, color: _textPrimary),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate(
                      'scan_or_type_student_barcode_hint',
                    ),
                    hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                    prefixIcon: Icon(
                      Remix.qr_scan_2_line,
                      size: 15,
                      color: _primarySoft,
                    ),
                    filled: true,
                    fillColor: _cardBg,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}
