import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:signature/signature.dart';

import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/student_permission_controller.dart';

class StudentPermissionScreen extends StatefulWidget {
  const StudentPermissionScreen({super.key});

  @override
  State<StudentPermissionScreen> createState() => _StudentPermissionScreenState();
}

class _StudentPermissionScreenState extends State<StudentPermissionScreen> {
  late StudentPermissionController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  final RxBool _isSearchExpanded = false.obs;
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // --- REFINED MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorDispens = const Color(0xFF0EA5E9);
  final Color _colorCounseling = const Color(0xFF8B5CF6);
  final Color _colorEarlyLeave = const Color(0xFF14B8A6);
  final Color _dangerSoft = const Color(0xFFF43F5E);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.50);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentPermissionController(context: context));
    _searchTextController = TextEditingController(text: controller.searchQuery.value);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    _isFabVisible.dispose();
    Get.delete<StudentPermissionController>();
    super.dispose();
  }

  Future<void> _pickFilterDateRange(BuildContext context) async {
    final now = DateTime.now();
    final initial = controller.filterDateRange.value ?? drp.DateRange(now, now);

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        minDate: DateTime(2020),
        maxDate: now.add(const Duration(days: 365)),
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) {
      controller.setFilterDateRange(picked);
    }
  }

  String _formatFilterDateRangeLabel(drp.DateRange? range, bool isMobile) {
    if (range == null) {
      return AppHelper.translate('all_dates');
    }
    if (range.start.year == range.end.year && range.start.month == range.end.month && range.start.day == range.end.day) {
      return DateFormat(isMobile ? 'dd MMM yy' : 'dd MMM yyyy').format(range.start);
    }
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat(isMobile ? 'dd MMM yy' : 'dd MMM yyyy').format(range.end)}";
  }

  void _showAdjustStudentPermissionDaysDialog(StudentPermissionModel perm) {
    final startDt = perm.startDate.toDate();
    final startOnly = DateTime(startDt.year, startDt.month, startDt.day);
    final initEnd = perm.endDate.toDate();
    DateTime tempEnd = DateTime(initEnd.year, initEnd.month, initEnd.day);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final int totalDays = tempEnd.difference(startOnly).inDays + 1;
          return Dialog(
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: _borderColor),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            Remix.calendar_check_line,
                            size: 18,
                            color: _primarySoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate('adjust_permission_days_title'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              Text(
                                perm.studentName,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${DateFormat('dd MMM yyyy').format(startOnly)} – ${DateFormat('dd MMM yyyy').format(tempEnd)}",
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "${AppHelper.translate('total_duration_days_label')}: $totalDays ${AppHelper.translate('days_label')}",
                            style: TextStyle(
                              fontSize: 11,
                              color: _primarySoft,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final delta in [-2, -1, 1, 2, 3])
                          InkWell(
                            onTap: () {
                              final candidate = tempEnd.add(Duration(days: delta));
                              if (!candidate.isBefore(startOnly)) {
                                setDialogState(() => tempEnd = candidate);
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: delta > 0 ? _primarySoft.withOpacity(0.10) : _dangerSoft.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: delta > 0 ? _primarySoft.withOpacity(0.30) : _dangerSoft.withOpacity(0.30),
                                ),
                              ),
                              child: Text(
                                "${delta > 0 ? '+$delta' : '$delta'} ${AppHelper.translate('days_label')}",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: delta > 0 ? _primarySoft : _dangerSoft,
                                ),
                              ),
                            ),
                          ),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: tempEnd,
                              firstDate: startOnly,
                              lastDate: startOnly.add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setDialogState(() => tempEnd = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _scaffoldBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.calendar_line,
                                  size: 13,
                                  color: _textPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('select_end_date_btn'),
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
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppHelper.translate('cancel'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (perm.endDate.toDate().difference(startOnly).inDays >= 1)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: DynamicButton(
                              onTap: () {
                                Navigator.pop(ctx);
                                controller.endPermissionEarly(perm);
                              },
                              backgroundColor: _colorPresent,
                              borderRadius: BorderRadius.circular(8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              builder: (_) => Text(
                                AppHelper.translate('end_permission_today_btn'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        DynamicButton(
                          onTap: () {
                            Navigator.pop(ctx);
                            controller.adjustPermissionDuration(perm, tempEnd);
                          },
                          backgroundColor: _primarySoft,
                          borderRadius: BorderRadius.circular(8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          builder: (_) => Text(
                            AppHelper.translate('save'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      controller.searchQuery.value = text;
      controller.updateDisplayItems();
    });
  }

  // Ikon Izin diubah ke Remix.mail_check_line (bukan file_paper_2_line yang kotak)
  ({Color color, String label, IconData icon}) _getCategoryMeta(String type) {
    switch (type) {
      case 'sick':
        return (color: _colorSick, label: 'Sakit', icon: Remix.heart_pulse_line);
      case 'dispensation':
        return (
          color: _colorDispens,
          label: 'Dispensasi',
          icon: Remix.medal_line,
        );
      case 'counseling':
        return (
          color: _colorCounseling,
          label: 'BK',
          icon: Remix.user_heart_line,
        );
      case 'problem':
        return (
          color: _dangerSoft,
          label: 'Kasus',
          icon: Remix.shield_user_line,
        );
      case 'early_leave':
        return (
          color: _colorEarlyLeave,
          label: 'Pulang Cepat',
          icon: Remix.logout_box_r_line,
        );
      case 'suspension':
        return (
          color: _dangerSoft,
          label: 'Skorsing',
          icon: Remix.forbid_2_line,
        );
      case 'other':
        return (
          color: Colors.blueGrey,
          label: 'Lainnya',
          icon: Remix.more_2_line,
        );
      case 'permission':
      default:
        return (
          color: _colorPerm,
          label: 'Izin',
          icon: Remix.mail_check_line,
        );
    }
  }

  ({Color color, String label, IconData icon}) _getStatusMeta(String status) {
    switch (status) {
      case 'present':
        return (
          color: _colorPresent,
          label: 'Hadir',
          icon: Remix.checkbox_circle_line,
        );
      case 'sick':
        return (
          color: _colorSick,
          label: 'Sakit',
          icon: Remix.heart_pulse_line,
        );
      case 'absent':
        return (
          color: _dangerSoft,
          label: 'Alpa',
          icon: Remix.close_circle_line,
        );
      case 'permission':
      default:
        return (
          color: _colorPerm,
          label: 'Izin',
          icon: Remix.mail_check_line,
        );
    }
  }

  /// Menghasilkan 1 label status terpadu agar tidak terjadi duplikasi badge [Izin] [Izin]
  ({String label, Color color}) _getUnifiedBadge(StudentPermissionModel p) {
    final cat = _getCategoryMeta(p.permissionType);
    final stat = _getStatusMeta(p.attendanceStatus);
    if (cat.label.toLowerCase() == stat.label.toLowerCase()) {
      return (label: cat.label, color: cat.color);
    }
    return (label: "${cat.label} • ${stat.label}", color: cat.color);
  }

  String _formatCompactDate(Timestamp startTs, Timestamp endTs) {
    final s = startTs.toDate();
    final e = endTs.toDate();
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return DateFormat('dd MMM yyyy').format(s);
    }
    if (s.year == e.year && s.month == e.month) {
      return "${DateFormat('dd').format(s)}–${DateFormat('dd MMM yyyy').format(e)}";
    }
    return "${DateFormat('dd MMM').format(s)} – ${DateFormat('dd MMM yyyy').format(e)}";
  }

  String _formatSlotBadgeLabel(StudentPermissionModel p) {
    if (p.isFullDay) return "Sehari Penuh";
    if (p.slotNumbers.isEmpty) return "Per Jam";
    final nums = List<int>.from(p.slotNumbers)..sort();
    bool isConsecutive = nums.length > 1;
    for (int i = 1; i < nums.length; i++) {
      if (nums[i] != nums[i - 1] + 1) {
        isConsecutive = false;
        break;
      }
    }
    if (isConsecutive) {
      return "Jam ${nums.first}–${nums.last}";
    }
    return "Jam ${nums.join(', ')}";
  }

  void _showImagePicker(BuildContext context) {
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          final getImage = await StorageService.getImage(
            source: ImageSource.camera,
            context: context,
            disableCrop: true,
          );
          if (getImage != null) controller.attachmentFile.value = getImage;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          final getImage = await StorageService.getImage(
            source: ImageSource.gallery,
            context: context,
            disableCrop: true,
          );
          if (getImage != null) controller.attachmentFile.value = getImage;
        },
      ),
    );
  }

  // ===========================================================================
  // 1. MINIMALIST DETAIL BOTTOM SHEET
  // ===========================================================================
  void _showDetailBottomSheet(StudentPermissionModel permission) {
    final unified = _getUnifiedBadge(permission);
    final dateText = _formatCompactDate(permission.startDate, permission.endDate);
    final scopeText = _formatSlotBadgeLabel(permission);

    final sortedSlotDetails = permission.slotDetails.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).padding.bottom + 22,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
          maxWidth: 560,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _borderColor),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    permission.studentName.isNotEmpty ? permission.studentName[0].toUpperCase() : '?',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: _textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        permission.studentName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "${permission.className} • $dateText • $scopeText",
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildMinimalStatusPill(unified.label, unified.color),
              ],
            ),
            const SizedBox(height: 18),
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!permission.isFullDay && (sortedSlotDetails.isNotEmpty || permission.slotNumbers.isNotEmpty)) ...[
                      Text(
                        "Jam Pelajaran",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                          color: _textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children:
                            (sortedSlotDetails.isNotEmpty
                                    ? sortedSlotDetails
                                    : permission.slotNumbers.map(
                                        (sn) => PermissionSlotDetail(
                                          slotNumber: sn,
                                          status: permission.attendanceStatus,
                                        ),
                                      ))
                                .map((sd) {
                                  final sm = _getStatusMeta(sd.status);
                                  final hasSubj = sd.subjectName != null && sd.subjectName!.isNotEmpty && sd.subjectName != '-' && !sd.subjectName!.startsWith('Jam Ke-');
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _scaffoldBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: sm.color,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          hasSubj ? "Jam ${sd.slotNumber} (${sd.subjectName})" : "Jam ${sd.slotNumber}",
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                })
                                .toList(),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      "Keterangan",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                        color: _textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        permission.reason.isNotEmpty ? permission.reason : "-",
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _textPrimary,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Oleh: ${permission.issuerName}",
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        if (controller.canManagePermission)
                          Wrap(
                            spacing: 4,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _showAdjustStudentPermissionDaysDialog(permission);
                                },
                                icon: Icon(
                                  Remix.calendar_check_line,
                                  size: 14,
                                  color: _colorPresent,
                                ),
                                label: Text(
                                  AppHelper.translate('adjust_days_short_btn'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _colorPresent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _showPermissionBottomSheet(permission: permission);
                                },
                                icon: const Icon(Remix.edit_line, size: 14),
                                label: const Text("Edit", style: TextStyle(fontSize: 11.5)),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _showDeleteDialog(permission);
                                },
                                icon: Icon(Remix.delete_bin_6_line, size: 14, color: _dangerSoft),
                                label: Text("Hapus", style: TextStyle(fontSize: 11.5, color: _dangerSoft)),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (permission.attachment != null && permission.attachment!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      PhotoViewerImage(
                        imageUrl: permission.attachment!,
                        borderRadius: 12,
                      ),
                    ],
                    if (permission.signature != null && permission.signature!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor),
                        ),
                        child: PhotoViewerImage(
                          imageUrl: permission.signature!,
                          borderRadius: 8,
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
    );
  }

  // ===========================================================================
  // 2. MINIMALIST INPUT BOTTOM SHEET
  // ===========================================================================
  Future<void> _showPermissionBottomSheet({
    StudentPermissionModel? permission,
  }) async {
    controller.resetForm();
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    if (permission != null) {
      controller.editingId.value = permission.id;
      controller.selectedDateRange.value = drp.DateRange(
        permission.startDate.toDate(),
        permission.endDate.toDate(),
      );
      controller.permissionType.value = permission.permissionType;
      controller.attendanceStatus.value = permission.attendanceStatus;
      controller.isFullDay.value = permission.isFullDay;
      controller.affectDailyStatus.value = permission.affectDailyStatus;
      controller.notesController.text = permission.reason;

      controller.attachmentUrl.value = permission.attachment;
      controller.signatureUrl.value = permission.signature;

      controller.selectedClass.value = controller.availableClasses.firstWhereOrNull((c) => c.id == permission.classroomId);
      if (controller.selectedClass.value != null) {
        await controller.onClassChanged(controller.selectedClass.value);
        controller.selectedStudent.value = controller.availableStudents.firstWhereOrNull((s) => s.userId == permission.studentId);
        await controller.loadClassSlotsForSelectedDate(
          existingSlotDetails: permission.slotDetails,
          existingSlotNumbers: permission.slotNumbers,
        );
      }
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: isDesktop ? 540 : double.infinity),
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  permission == null ? "Tambah Perizinan" : "Edit Perizinan",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    color: _textPrimary,
                  ),
                ),
                Obx(() {
                  final bool fullDay = controller.isFullDay.value;
                  return Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildModeSegmentPill(
                          label: "Sehari Penuh",
                          active: fullDay,
                          onTap: () => controller.toggleScopeMode(true),
                        ),
                        _buildModeSegmentPill(
                          label: "Per Jam",
                          active: !fullDay,
                          onTap: () => controller.toggleScopeMode(false),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
            const SizedBox(height: 16),

            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSectionLabel("Tanggal / Rentang"),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => _pickDateRange(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Obx(
                        () => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Remix.calendar_line,
                                color: _primarySoft,
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _formatDateRange(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                              if (controller.isMultiDayRange)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _primarySoft.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    "${controller.selectedDateRange.value!.end.difference(controller.selectedDateRange.value!.start).inDays + 1} Hari",
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: _primarySoft,
                                    ),
                                  ),
                                ),
                              Icon(
                                Remix.arrow_down_s_line,
                                color: _textSecondary,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Obx(() {
                      final bool isEditing = controller.editingId.value != null;
                      return IgnorePointer(
                        ignoring: isEditing,
                        child: Opacity(
                          opacity: isEditing ? 0.65 : 1.0,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSectionLabel("Kelas"),
                                    const SizedBox(height: 6),
                                    if (controller.isLoadingClasses.value)
                                      const SizedBox(
                                        height: 38,
                                        child: LoadingAnimationWidget(),
                                      )
                                    else
                                      Container(
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<ClassroomModel>(
                                            isExpanded: true,
                                            dropdownColor: _cardBg,
                                            borderRadius: BorderRadius.circular(10),
                                            padding: const EdgeInsets.symmetric(horizontal: 11),
                                            hint: Text(
                                              "Pilih",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: _textSecondary,
                                              ),
                                            ),
                                            value: controller.availableClasses.firstWhereOrNull((c) => c.id == controller.selectedClass.value?.id),
                                            items: controller.availableClasses.map((cls) {
                                              return DropdownMenuItem(
                                                value: cls,
                                                child: Text(
                                                  cls.name ?? '-',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: controller.onClassChanged,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSectionLabel("Siswa"),
                                    const SizedBox(height: 6),
                                    if (controller.isLoadingStudents.value)
                                      const SizedBox(
                                        height: 38,
                                        child: LoadingAnimationWidget(),
                                      )
                                    else
                                      Container(
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<StudentAdmissionModel>(
                                            isExpanded: true,
                                            dropdownColor: _cardBg,
                                            borderRadius: BorderRadius.circular(10),
                                            padding: const EdgeInsets.symmetric(horizontal: 11),
                                            hint: Text(
                                              "Pilih Siswa",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: _textSecondary,
                                              ),
                                            ),
                                            value: controller.availableStudents.firstWhereOrNull((s) => s.userId == controller.selectedStudent.value?.userId),
                                            items: controller.availableStudents.map((std) {
                                              return DropdownMenuItem(
                                                value: std,
                                                child: Text(
                                                  std.name ?? '-',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              controller.errorMessage.value = '';
                                              controller.selectedStudent.value = val;
                                            },
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),

                    _buildSectionLabel("Kategori"),
                    const SizedBox(height: 6),
                    Obx(
                      () => Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildCategoryOption('permission', 'Izin', Remix.mail_check_line, _colorPerm),
                          _buildCategoryOption('sick', 'Sakit', Remix.heart_pulse_line, _colorSick),
                          _buildCategoryOption('dispensation', 'Dispensasi', Remix.medal_line, _colorDispens),
                          _buildCategoryOption('counseling', 'BK', Remix.user_heart_line, _colorCounseling),
                          _buildCategoryOption('early_leave', 'Pulang Cepat', Remix.logout_box_r_line, _colorEarlyLeave),
                          _buildCategoryOption('problem', 'Kasus', Remix.shield_user_line, _dangerSoft),
                          _buildCategoryOption('suspension', 'Skorsing', Remix.forbid_2_line, _dangerSoft),
                          _buildCategoryOption('other', 'Lainnya', Remix.more_2_line, Colors.blueGrey),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildSectionLabel("Status Absen"),
                    const SizedBox(height: 6),
                    Obx(
                      () => Row(
                        children: [
                          Expanded(
                            child: _buildStatusOption('permission', 'Izin', Remix.mail_check_line, _colorPerm),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildStatusOption('sick', 'Sakit', Remix.heart_pulse_line, _colorSick),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildStatusOption('present', 'Hadir', Remix.checkbox_circle_line, _colorPresent),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildStatusOption('absent', 'Alpa', Remix.close_circle_line, _dangerSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Obx(() {
                      if (controller.isFullDay.value) {
                        return const SizedBox.shrink();
                      }
                      return _buildMinimalistPerSlotSection();
                    }),

                    _buildSectionLabel("Keterangan"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: controller.notesController,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: _textPrimary,
                      ),
                      onChanged: (_) => controller.errorMessage.value = '',
                      decoration: InputDecoration(
                        hintText: "Contoh: Latihan gerak jalan, izin keluarga...",
                        hintStyle: TextStyle(
                          fontSize: 11.5,
                          color: _textSecondary.withOpacity(0.55),
                        ),
                        filled: true,
                        fillColor: _scaffoldBg,
                        contentPadding: const EdgeInsets.all(12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildCompactAttachmentAndSignatureSection(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            Obx(() {
              if (controller.errorMessage.value.isNotEmpty) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _dangerSoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.error_warning_fill, color: _dangerSoft, size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          controller.errorMessage.value,
                          style: TextStyle(
                            color: _dangerSoft,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            }),

            Obx(() {
              if (controller.isSubmitting.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              return SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: () => controller.submitPermission(ctx),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(11),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  builder: (_) => Text(
                    permission == null ? "Simpan" : "Perbarui",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSegmentPill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : const [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? _textPrimary : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 11,
        color: _textSecondary,
      ),
    );
  }

  Widget _buildMinimalistPerSlotSection() {
    if (controller.selectedClass.value == null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Text(
          "Pilih Kelas terlebih dahulu untuk memilih Jam Pelajaran.",
          style: TextStyle(fontSize: 11, color: _textSecondary),
        ),
      );
    }

    if (controller.isLoadingSlots.value) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: LoadingAnimationWidget()),
      );
    }

    final slots = controller.availableClassSlots;
    final selectedSet = controller.selectedSlotNumbers;
    final bool multiDay = controller.isMultiDayRange;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                multiDay ? "Jam Pelajaran (${selectedSet.length} dipilih • Tiap hari)" : "Jam Pelajaran (${selectedSet.length}/${slots.length})",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  color: _textSecondary,
                ),
              ),
              Row(
                children: [
                  InkWell(
                    onTap: controller.selectAllSlots,
                    child: Text(
                      "Semua",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _primarySoft,
                      ),
                    ),
                  ),
                  if (selectedSet.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: controller.clearSelectedSlots,
                      child: Text(
                        "Reset",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _dangerSoft,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: slots.map((slot) {
              final int sNum = slot.slotNumber;
              final bool isSelected = selectedSet.contains(sNum);
              final bool showSubj = !multiDay && slot.subjectName != null && slot.subjectName != '-' && !slot.subjectName!.startsWith('Jam Ke-');

              return GestureDetector(
                onTap: () => controller.toggleSlotSelection(sNum),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: EdgeInsets.symmetric(
                    horizontal: showSubj ? 9 : 11,
                    vertical: 6.5,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? _primarySoft : _cardBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? _primarySoft : _borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Jam $sNum",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : _textPrimary,
                        ),
                      ),
                      if (showSubj) ...[
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 85),
                          child: Text(
                            "• ${slot.subjectName}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: isSelected ? Colors.white.withOpacity(0.85) : _textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => controller.affectDailyStatus.value = !controller.affectDailyStatus.value,
            child: Row(
              children: [
                Icon(
                  controller.affectDailyStatus.value ? Remix.checkbox_fill : Remix.checkbox_blank_line,
                  size: 15,
                  color: controller.affectDailyStatus.value ? _primarySoft : _textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "Ubah juga status harian di rekap",
                    style: TextStyle(
                      fontSize: 11,
                      color: _textSecondary,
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

  Widget _buildCompactAttachmentAndSignatureSection() {
    return Obx(() {
      final attFile = controller.attachmentFile.value;
      final attUrl = controller.attachmentUrl.value;
      final sigUrl = controller.signatureUrl.value;
      final hasPhoto = attFile != null || (attUrl != null && attUrl.isNotEmpty);
      final showSig = controller.showSignaturePad.value || (sigUrl != null && sigUrl.isNotEmpty);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _showImagePicker(context),
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: hasPhoto ? _primarySoft.withOpacity(0.4) : _borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          hasPhoto ? Remix.image_fill : Remix.image_add_line,
                          size: 14,
                          color: hasPhoto ? _primarySoft : _textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          hasPhoto ? "Ganti Foto" : "Foto Surat",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: hasPhoto ? _primarySoft : _textSecondary,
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
                  onTap: () => controller.showSignaturePad.value = !controller.showSignaturePad.value,
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: showSig ? _primarySoft.withOpacity(0.4) : _borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Remix.quill_pen_line,
                          size: 14,
                          color: showSig ? _primarySoft : _textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          showSig ? "Tutup TTD" : "Tanda Tangan",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: showSig ? _primarySoft : _textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (attFile != null) ...[
            const SizedBox(height: 8),
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: kIsWeb ? Image.network(attFile.path, height: 100, width: double.infinity, fit: BoxFit.cover) : Image.file(File(attFile.path), height: 100, width: double.infinity, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: InkWell(
                    onTap: () => controller.attachmentFile.value = null,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Remix.close_line, size: 13, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (attUrl != null && attUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PhotoViewerImage(imageUrl: attUrl, borderRadius: 9),
                ),
                IconButton(
                  onPressed: () => controller.attachmentUrl.value = null,
                  icon: Icon(Remix.delete_bin_line, size: 15, color: _dangerSoft),
                ),
              ],
            ),
          ],
          if (showSig) ...[
            const SizedBox(height: 8),
            if (sigUrl != null && sigUrl.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: _borderColor),
                      ),
                      child: PhotoViewerImage(imageUrl: sigUrl, borderRadius: 8),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      controller.signatureUrl.value = null;
                      controller.signatureController.clear();
                    },
                    icon: Icon(Remix.refresh_line, size: 15, color: _dangerSoft),
                  ),
                ],
              )
            else
              Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      border: Border.all(color: _borderColor),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Signature(
                        controller: controller.signatureController,
                        height: 100,
                        backgroundColor: _scaffoldBg,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 8,
                    child: InkWell(
                      onTap: () => controller.signatureController.clear(),
                      child: Text(
                        "Hapus",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _dangerSoft,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ],
      );
    });
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now(), DateTime.now());

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        minDate: DateTime(2020),
        maxDate: DateTime.now().add(const Duration(days: 365)),
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) {
      await controller.changeDateRange(picked);
    }
  }

  String _formatDateRange() {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";

    if (range.start.year == range.end.year && range.start.month == range.end.month && range.start.day == range.end.day) {
      return DateFormat('EEEE, dd MMM yyyy').format(range.start);
    }

    return "${DateFormat('dd MMM').format(range.start)} – ${DateFormat('dd MMM yyyy').format(range.end)}";
  }

  Widget _buildCategoryOption(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    final isSelected = controller.permissionType.value == value;

    return GestureDetector(
      onTap: () => controller.onPermissionTypeChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _primarySoft.withOpacity(0.45) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected ? _primarySoft : _textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _primarySoft : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusOption(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    final isSelected = controller.attendanceStatus.value == value;

    return GestureDetector(
      onTap: () => controller.onGlobalAttendanceStatusChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.10) : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.45) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: isSelected ? color : _textSecondary.withOpacity(0.4),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? color : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. MAIN SCREEN (SMART VIEW BIG DATA + CLEAN MONOCHROME-FIRST LIST)
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile && controller.canManagePermission
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isMobile ? 80.0 : 16.0),
                    child: FloatingActionButton.extended(
                      onPressed: () => _showPermissionBottomSheet(),
                      backgroundColor: _primarySoft,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      icon: const Icon(EvaIcons.plus, size: 17),
                      label: const Text(
                        "Tambah",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Obx(() {
        final filteredList = controller.displayPermissions;
        final isGroupedMode = controller.smartViewMode.value == 'by_class';

        return Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ClipRRect(
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
            child: Container(
              color: theme.cardColor,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.axis != Axis.vertical) return false;

                  if (notification is UserScrollNotification) {
                    if (notification.direction == ScrollDirection.reverse) {
                      if (_isFabVisible.value) _isFabVisible.value = false;
                    } else if (notification.direction == ScrollDirection.forward) {
                      if (!_isFabVisible.value) _isFabVisible.value = true;
                    }
                  }

                  // Big Data Infinite Scroll Trigger
                  if (notification.metrics.pixels >= notification.metrics.maxScrollExtent - 240) {
                    controller.loadMorePermissions();
                  }
                  return false;
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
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
                            isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                            const SizedBox(height: 14),
                            _buildCatchyAnalyticsSection(isMobile),
                            const SizedBox(height: 12),
                            _buildSmartToolbarAndFilters(isMobile),
                          ],
                        ),
                      ),
                    ),
                    if (!isMobile && !isGroupedMode)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyTableHeaderDelegate(
                          height: 40.0,
                          child: _buildTableHeader(),
                        ),
                      ),
                    if (controller.isLoading.value)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: LoadingAnimationWidget(),
                        ),
                      )
                    else if (filteredList.isEmpty)
                      SliverToBoxAdapter(child: _buildEmptyState())
                    else if (isGroupedMode)
                      _buildSmartGroupedClassSliver(isMobile)
                    else
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            return isMobile ? _buildMobileRow(filteredList[index]) : _buildDesktopTableRow(filteredList[index]);
                          },
                          childCount: filteredList.length,
                        ),
                      ),
                    if (controller.isLoadingMore.value)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: LoadingAnimationWidget()),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: isMobile ? MediaQuery.of(context).padding.bottom + 72 : 32,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // 4. SMART VIEW TOOLBAR (CLASS FILTER + VIEW MODE SWITCHER + FILTER CHIPS)
  // ===========================================================================
  Widget _buildSmartToolbarAndFilters(bool isMobile) {
    return Obx(() {
      final activeCat = controller.selectedCategoryFilter.value;
      final isGrouped = controller.smartViewMode.value == 'by_class';
      final filters = [
        ('all', 'Semua'),
        ('today', 'Hari Ini'),
        ('per_slot', 'Per Jam'),
        ('full_day', 'Sehari Penuh'),
        ('permission', 'Izin'),
        ('sick', 'Sakit'),
        ('dispensation', 'Dispensasi'),
        ('counseling', 'BK'),
        ('problem', 'Kasus'),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Smart View Mode Toggle (Ringkas vs Per Kelas)
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildViewModeChip(
                      icon: Remix.list_check_2,
                      label: "Ringkas",
                      active: !isGrouped,
                      onTap: () => controller.smartViewMode.value = 'compact',
                    ),
                    _buildViewModeChip(
                      icon: Remix.folder_3_line,
                      label: "Per Kelas",
                      active: isGrouped,
                      onTap: () => controller.smartViewMode.value = 'by_class',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Filter Tanggal / Rentang Tanggal (DateRange)
              InkWell(
                onTap: () => _pickFilterDateRange(context),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: controller.filterDateRange.value != null ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: controller.filterDateRange.value != null ? _primarySoft.withOpacity(0.45) : _borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.calendar_event_line,
                        size: 13.5,
                        color: controller.filterDateRange.value != null ? _primarySoft : _textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _formatFilterDateRangeLabel(
                          controller.filterDateRange.value,
                          isMobile,
                        ),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: controller.filterDateRange.value != null ? FontWeight.w600 : FontWeight.w500,
                          color: controller.filterDateRange.value != null ? _primarySoft : _textPrimary,
                        ),
                      ),
                      if (controller.filterDateRange.value != null) ...[
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: controller.clearFilterDateRange,
                          child: Icon(
                            Remix.close_circle_fill,
                            size: 13.5,
                            color: _primarySoft,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Compact Class Filter Dropdown for Big Data
              Expanded(
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Builder(
                    builder: (_) {
                      final seenIds = <String>{};
                      final uniqueClasses = controller.availableClasses.where((c) {
                        final id = (c.id ?? '').trim();
                        if (id.isEmpty || seenIds.contains(id)) return false;
                        seenIds.add(id);
                        return true;
                      }).toList();
                      final rawVal = controller.selectedClassFilter.value;
                      final String? safeVal = (rawVal != null && seenIds.contains(rawVal)) ? rawVal : null;

                      return DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          dropdownColor: _cardBg,
                          borderRadius: BorderRadius.circular(10),
                          value: safeVal,
                          hint: Text(
                            AppHelper.translate('all_classes'),
                            style: TextStyle(fontSize: 11, color: _textSecondary),
                          ),
                          icon: Icon(
                            Remix.arrow_down_s_line,
                            size: 14,
                            color: _textSecondary,
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                AppHelper.translate('all_classes'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            ...uniqueClasses.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(
                                  c.name ?? '-',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          onChanged: controller.setClassFilter,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: filters.map((item) {
                final bool isSelected = activeCat == item.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => controller.setCategoryFilter(item.$1),
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected ? _textPrimary : _scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? _textPrimary : _borderColor,
                        ),
                      ),
                      child: Text(
                        item.$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? _cardBg : _textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildViewModeChip({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: active ? _textPrimary : _textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? _textPrimary : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 5. SMART GROUPED BY CLASS VIEW (FOR BIG DATA)
  // ===========================================================================
  Widget _buildSmartGroupedClassSliver(bool isMobile) {
    final grouped = controller.groupedByClass;
    final classKeys = grouped.keys.toList();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final clsName = classKeys[index];
            final items = grouped[clsName]!;

            return Obx(() {
              final bool isExpanded = controller.expandedClassGroups.contains(clsName);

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
                      onTap: () => controller.toggleClassGroup(clsName),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Text(
                                clsName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              "${items.length} Data",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textSecondary,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                              size: 16,
                              color: _textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded) ...[
                      Divider(height: 1, color: _borderColor),
                      ...items.map((p) => _buildMobileRow(p, insideGroup: true)),
                    ],
                  ],
                ),
              );
            });
          },
          childCount: classKeys.length,
        ),
      ),
    );
  }

  // ===========================================================================
  // 6. CATCHY ANALYTICS GRAPH SECTION
  // ===========================================================================
  Widget _buildCatchyAnalyticsSection(bool isMobile) {
    final metrics = controller.summaryMetrics;
    final trend = controller.last7DaysTrend;

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMiniStatTile(
                  label: "Hari Ini",
                  value: "${metrics['today'] ?? 0}",
                  color: _colorPresent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: "Per Jam",
                  value: "${metrics['per_slot'] ?? 0}",
                  color: _colorCounseling,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: "Sehari",
                  value: "${metrics['full_day'] ?? 0}",
                  color: _primarySoft,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniStatTile(
                  label: "Total",
                  value: "${metrics['total'] ?? 0}",
                  color: _colorSick,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Tren 7 Hari Terakhir",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
              Row(
                children: [
                  _buildLegendDot(_primarySoft, "Total"),
                  const SizedBox(width: 10),
                  _buildLegendDot(_colorCounseling, "Per Jam"),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: isMobile ? 76 : 92,
            width: double.infinity,
            child: CustomPaint(
              painter: _PermissionSplineChartPainter(
                points: trend,
                primaryColor: _primarySoft,
                secondaryColor: _colorCounseling,
                textColor: _textSecondary,
                isDark: _isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Perizinan & Penanganan Siswa",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "Kelola izin harian, dispensasi per jam pelajaran, dan bimbingan siswa",
                style: TextStyle(fontSize: 12, color: theme.disabledColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        _buildDesktopSearchAndActions(),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return SizedBox(
      height: 38,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  "Perizinan Siswa",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              InkWell(
                onTap: () => context.go(AppUrl.studentPoint),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 5,
                  ),
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: _colorCounseling.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _colorCounseling.withOpacity(0.32),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.medal_2_line,
                        size: 13.5,
                        color: _colorCounseling,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('points_short'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _colorCounseling,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildHeaderCircleIconButton(
                icon: EvaIcons.searchOutline,
                isActive: controller.searchQuery.value.isNotEmpty,
                onTap: () => _isSearchExpanded.value = true,
              ),
            ],
          ),
          Obx(() {
            final isExpanded = _isSearchExpanded.value;
            return AnimatedPositioned(
              duration: const Duration(milliseconds: 260),
              curve: Curves.fastOutSlowIn,
              top: 0,
              bottom: 0,
              left: isExpanded ? 0 : screenWidth,
              right: isExpanded ? 0 : -screenWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(EvaIcons.searchOutline, size: 15, color: _textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !isExpanded,
                        child: TextField(
                          controller: _searchTextController,
                          onChanged: _onSearchTextChanged,
                          decoration: InputDecoration(
                            hintText: "Cari siswa atau kelas...",
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: theme.disabledColor,
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    if (_searchTextController.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                        child: Icon(EvaIcons.closeCircle, size: 15, color: theme.disabledColor),
                      ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        _isSearchExpanded.value = false;
                        FocusScope.of(context).unfocus();
                      },
                      child: Text(
                        "Tutup",
                        style: TextStyle(
                          color: _primarySoft,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeaderCircleIconButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: theme.colorScheme.onSurface, size: 19),
          splashRadius: 18,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
        ),
        if (isActive)
          Positioned(
            top: 3,
            right: 3,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: _primarySoft,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopSearchAndActions() {
    final theme = Theme.of(context);

    return Row(
      children: [
        SizedBox(
          height: 36,
          width: 210,
          child: TextField(
            controller: _searchTextController,
            onChanged: _onSearchTextChanged,
            decoration: AppDecoration.customInputDecoration(
              context,
              prefixIcon: Icon(EvaIcons.searchOutline, size: 15, color: theme.disabledColor),
              suffixIcon: (_searchTextController.text.isNotEmpty)
                  ? InkWell(
                      onTap: () {
                        _searchTextController.clear();
                        controller.searchQuery.value = '';
                        controller.updateDisplayItems();
                      },
                      child: Icon(EvaIcons.closeCircle, size: 14, color: theme.disabledColor),
                    )
                  : null,
              hintText: "Cari siswa / kelas...",
            ),
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => context.go(AppUrl.studentPoint),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: _colorCounseling.withOpacity(0.10),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: _colorCounseling.withOpacity(0.34),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.medal_2_line,
                  size: 14,
                  color: _colorCounseling,
                ),
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate('student_points_menu'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    color: _colorCounseling,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (controller.canManagePermission) ...[
          const SizedBox(width: 10),
          DynamicButton(
            onTap: () => _showPermissionBottomSheet(),
            backgroundColor: _primarySoft,
            builder: (isHovered) => const Row(
              spacing: 6,
              children: [
                Icon(EvaIcons.plus, size: 15, color: Colors.white),
                Text(
                  "Tambah",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        border: Border(
          top: BorderSide(color: _borderColor),
          bottom: BorderSide(color: _borderColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: _tableCellHeader("SISWA")),
          Expanded(flex: 2, child: _tableCellHeader("STATUS")),
          Expanded(flex: 2, child: _tableCellHeader("CAKUPAN")),
          Expanded(flex: 3, child: _tableCellHeader("KETERANGAN")),
          Expanded(flex: 2, child: _tableCellHeader("TANGGAL")),
          SizedBox(
            width: 68,
            child: Align(
              alignment: Alignment.centerRight,
              child: _tableCellHeader("AKSI"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableCellHeader(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: _textSecondary,
        letterSpacing: 0.4,
      ),
    );
  }

  // ===========================================================================
  // 7. ULTRA-CLEAN MINIMALIST DESKTOP & MOBILE ROWS (ZERO RAINBOW NOISE!)
  // ===========================================================================
  Widget _buildDesktopTableRow(StudentPermissionModel permission) {
    final unified = _getUnifiedBadge(permission);
    final dateText = _formatCompactDate(permission.startDate, permission.endDate);
    final scopeText = _formatSlotBadgeLabel(permission);

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: _scaffoldBg.withOpacity(0.5),
          onTap: () => _showDetailBottomSheet(permission),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          permission.studentName.isNotEmpty ? permission.studentName[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              permission.studentName,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              permission.className,
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildMinimalStatusPill(unified.label, unified.color),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    scopeText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _textPrimary.withOpacity(0.8),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      permission.reason.isEmpty ? "-" : permission.reason,
                      style: TextStyle(
                        fontSize: 12,
                        color: _textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    dateText,
                    style: TextStyle(color: _textSecondary, fontSize: 11.5),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (controller.canManagePermission) ...[
                        IconButton(
                          icon: Icon(Remix.edit_line, size: 15, color: _textSecondary),
                          onPressed: () => _showPermissionBottomSheet(permission: permission),
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          icon: Icon(Remix.delete_bin_6_line, size: 15, color: _textSecondary),
                          onPressed: () => _showDeleteDialog(permission),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileRow(
    StudentPermissionModel permission, {
    bool insideGroup = false,
  }) {
    final unified = _getUnifiedBadge(permission);
    final dateText = _formatCompactDate(permission.startDate, permission.endDate);
    final scopeText = _formatSlotBadgeLabel(permission);

    return InkWell(
      onTap: () => _showDetailBottomSheet(permission),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: insideGroup ? 14 : 16,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: _borderColor)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Neutral Monochrome Avatar (Tidak warna-warni mencolok)
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _borderColor),
              ),
              alignment: Alignment.center,
              child: Text(
                permission.studentName.isNotEmpty ? permission.studentName[0].toUpperCase() : '?',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: _textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 11),

            // Student Name + Single Inline Metadata Line + Clean Reason
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    permission.studentName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    insideGroup ? "$dateText • $scopeText" : "${permission.className} • $dateText • $scopeText",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: _textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (permission.reason.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      permission.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSecondary.withOpacity(0.75),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Single Minimalist Status Badge (Hanya 1 badge dengan titik indikator 6px!)
            _buildMinimalStatusPill(unified.label, unified.color),
          ],
        ),
      ),
    );
  }

  /// Badge minimalis modern: latar netral/lembut dengan 1 titik warna 6px (tanpa ikon berulang)
  Widget _buildMinimalStatusPill(String label, Color dotColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(StudentPermissionModel permission) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          "Hapus Data?",
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
        ),
        content: Text(
          "Hapus data perizinan ${permission.studentName}?",
          style: TextStyle(fontSize: 13, color: _textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Batal", style: TextStyle(color: _textSecondary)),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deletePermission(permission.id!);
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => const Text(
              "Hapus",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          children: [
            Icon(
              EvaIcons.inboxOutline,
              size: 40,
              color: Theme.of(context).disabledColor.withOpacity(0.3),
            ),
            const SizedBox(height: 10),
            Text(
              "Belum ada data perizinan",
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER: 7-DAY SMOOTH SPLINE AREA CHART
// =============================================================================
class _PermissionSplineChartPainter extends CustomPainter {
  final List<({String label, DateTime date, int count, int perSlotCount})> points;
  final Color primaryColor;
  final Color secondaryColor;
  final Color textColor;
  final bool isDark;

  _PermissionSplineChartPainter({
    required this.points,
    required this.primaryColor,
    required this.secondaryColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const double bottomLabelHeight = 18.0;
    const double topPad = 14.0;
    final double chartHeight = size.height - bottomLabelHeight - topPad;
    final double chartWidth = size.width;

    int maxVal = 1;
    for (final p in points) {
      if (p.count > maxVal) maxVal = p.count;
    }

    final Paint gridPaint = Paint()
      ..color = textColor.withOpacity(0.08)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, topPad), Offset(chartWidth, topPad), gridPaint);
    canvas.drawLine(
      Offset(0, topPad + chartHeight * 0.5),
      Offset(chartWidth, topPad + chartHeight * 0.5),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, topPad + chartHeight),
      Offset(chartWidth, topPad + chartHeight),
      gridPaint,
    );

    final int n = points.length;
    final double stepX = n > 1 ? chartWidth / (n - 1) : chartWidth;

    final List<Offset> totalCoords = [];
    final List<Offset> slotCoords = [];

    for (int i = 0; i < n; i++) {
      final double x = i * stepX;
      final double normTotal = points[i].count / maxVal;
      final double normSlot = points[i].perSlotCount / maxVal;

      totalCoords.add(Offset(x, topPad + chartHeight * (1.0 - normTotal)));
      slotCoords.add(Offset(x, topPad + chartHeight * (1.0 - normSlot)));
    }

    Path buildSmoothPath(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 0; i < pts.length - 1; i++) {
        final p0 = pts[i];
        final p1 = pts[i + 1];
        final midX = (p0.dx + p1.dx) * 0.5;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      return path;
    }

    final Path totalCurve = buildSmoothPath(totalCoords);
    final Path totalArea = Path.from(totalCurve)
      ..lineTo(totalCoords.last.dx, topPad + chartHeight)
      ..lineTo(totalCoords.first.dx, topPad + chartHeight)
      ..close();

    canvas.drawPath(
      totalArea,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, topPad),
          Offset(0, topPad + chartHeight),
          [
            primaryColor.withOpacity(isDark ? 0.24 : 0.16),
            primaryColor.withOpacity(0.0),
          ],
        ),
    );

    canvas.drawPath(
      totalCurve,
      Paint()
        ..color = primaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    final Path slotCurve = buildSmoothPath(slotCoords);
    canvas.drawPath(
      slotCurve,
      Paint()
        ..color = secondaryColor.withOpacity(0.80)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );

    for (int i = 0; i < n; i++) {
      final Offset pt = totalCoords[i];
      canvas.drawCircle(
        pt,
        3.0,
        Paint()..color = isDark ? const Color(0xFF141B26) : Colors.white,
      );
      canvas.drawCircle(pt, 2.0, Paint()..color = primaryColor);

      if (points[i].count > 0) {
        final valTp = TextPainter(
          text: TextSpan(
            text: '${points[i].count}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        valTp.paint(
          canvas,
          Offset(
            (pt.dx - valTp.width * 0.5).clamp(0.0, chartWidth - valTp.width),
            math.max(0.0, pt.dy - 12),
          ),
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: i == n - 1 ? FontWeight.w700 : FontWeight.w500,
            color: i == n - 1 ? primaryColor : textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(
          (pt.dx - tp.width * 0.5).clamp(0.0, chartWidth - tp.width),
          topPad + chartHeight + 4,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PermissionSplineChartPainter oldDelegate) => true;
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 40.0});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
