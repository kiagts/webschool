import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_form_controller.dart';
import 'custom_attendance_permission_list_screen.dart';

class CustomAttendanceFormScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? existingSession;

  const CustomAttendanceFormScreen({super.key, this.existingSession});

  @override
  State<CustomAttendanceFormScreen> createState() => _CustomAttendanceFormScreenState();
}

class _CustomAttendanceFormScreenState extends State<CustomAttendanceFormScreen> {
  late CustomAttendanceFormController controller;

  static const Color _pointPurple = Color(0xFF8B5CF6);
  static const Color _rewardGreen = Color(0xFF10B981);
  static const Color _sanctionRose = Color(0xFFE11D48);
  static const Color _roseColor = Color(0xFFEC4899);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CustomAttendanceFormController(
        context: context,
        existingSession: widget.existingSession,
      ),
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<CustomAttendanceFormController>()) {
      Get.delete<CustomAttendanceFormController>();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initial = isEndDate ? (controller.selectedEndDate.value ?? controller.selectedDate.value ?? DateTime.now()) : (controller.selectedDate.value ?? DateTime.now());

    final firstDate = isEndDate ? (controller.selectedDate.value ?? DateTime(2020)) : DateTime(2020);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(2032),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      if (isEndDate) {
        controller.selectedEndDate.value = picked;
      } else {
        controller.selectedDate.value = picked;
        if (controller.isDateRange && controller.selectedEndDate.value != null && controller.selectedEndDate.value!.isBefore(picked)) {
          controller.selectedEndDate.value = picked.add(
            const Duration(days: 1),
          );
        }
      }
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final initial = isStart ? (controller.startTime.value ?? const TimeOfDay(hour: 7, minute: 30)) : (controller.endTime.value ?? const TimeOfDay(hour: 12, minute: 30));

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (picked != null) {
      if (isStart) {
        controller.startTime.value = picked;
      } else {
        controller.endTime.value = picked;
      }
    }
  }

  // ===========================================================================
  // DIALOG PENJELASAN SISTEM POIN KEGIATAN, DETEKSI BOLOS & STREAK FREEZE
  // ===========================================================================
  void _showCustomPointGuideDialog() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleBorder = isDark ? Colors.white.withOpacity(0.07) : theme.dividerColor.withOpacity(0.08);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: theme.cardColor,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 630),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _pointPurple.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Remix.medal_2_line,
                          size: 16,
                          color: _pointPurple,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('custom_point_guide_dialog_title'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.translate('custom_point_guide_dialog_subtitle'),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: const Icon(Remix.close_line, size: 18),
                        onPressed: () => Navigator.pop(dialogCtx),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: subtleBorder),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildGuideBox(
                          title: AppHelper.translate('custom_guide_skip_vs_absent_title'),
                          badge: AppHelper.translate('negative_point_label'),
                          color: _sanctionRose,
                          description: AppHelper.translate('custom_guide_skip_vs_absent_desc'),
                          example: AppHelper.translate('custom_guide_skip_vs_absent_example'),
                          subtleBorder: subtleBorder,
                        ),
                        const SizedBox(height: 10),
                        _buildGuideBox(
                          title: AppHelper.translate('custom_guide_streak_reward_title'),
                          badge: AppHelper.translate('positive_point_label'),
                          color: _rewardGreen,
                          description: AppHelper.translate('custom_guide_streak_reward_desc'),
                          example: AppHelper.translate('custom_guide_streak_reward_example'),
                          subtleBorder: subtleBorder,
                        ),
                        const SizedBox(height: 10),
                        _buildGuideBox(
                          title: AppHelper.translate('custom_guide_freeze_streak_title'),
                          badge: AppHelper.translate('menstruation_reason_category'),
                          color: _roseColor,
                          description: AppHelper.translate('custom_guide_freeze_streak_desc'),
                          example: AppHelper.translate('custom_guide_freeze_streak_example'),
                          subtleBorder: subtleBorder,
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: subtleBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      height: 34,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => Navigator.pop(dialogCtx),
                        child: Text(
                          AppHelper.translate('understand_close_btn'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuideBox({
    required String title,
    required String badge,
    required Color color,
    required String description,
    required String example,
    required Color subtleBorder,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: theme.colorScheme.onSurface.withOpacity(0.78),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.06),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              example,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: color,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showOfficerPickerBottomSheet(
    BuildContext context, {
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    controller.officerSearchController.clear();
    controller.setOfficerRoleFilter('all');
    final isScannerOpen = false.obs;
    String lastCode = '';
    DateTime? lastTime;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalCtx).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: Theme.of(modalCtx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 34,
                height: 3.5,
                decoration: BoxDecoration(
                  color: Theme.of(modalCtx).dividerColor.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate(
                              'select_officer_teacher_staff_student',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate('select_officer_level_desc'),
                            style: TextStyle(fontSize: 10.5, color: textSub),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Remix.close_line, size: 18),
                      onPressed: () => Navigator.pop(modalCtx),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Obx(() {
                  final activeFilter = controller.officerRoleFilter.value;
                  final scanning = isScannerOpen.value;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildRoleFilterPill(
                        label: AppHelper.translate('all'),
                        icon: Remix.team_line,
                        isSelected: activeFilter == 'all',
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        inputBg: inputBg,
                        textMain: textMain,
                        textSub: textSub,
                        onTap: () => controller.setOfficerRoleFilter('all'),
                      ),
                      _buildRoleFilterPill(
                        label: AppHelper.translate('teacher_and_staff_tab'),
                        icon: Remix.user_star_line,
                        isSelected: activeFilter == 'teacher_staff',
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        inputBg: inputBg,
                        textMain: textMain,
                        textSub: textSub,
                        onTap: () => controller.setOfficerRoleFilter('teacher_staff'),
                      ),
                      _buildRoleFilterPill(
                        label: AppHelper.translate('students'),
                        icon: Remix.graduation_cap_line,
                        isSelected: activeFilter == 'student',
                        primaryColor: _rewardGreen,
                        borderColor: borderColor,
                        inputBg: inputBg,
                        textMain: textMain,
                        textSub: textSub,
                        onTap: () => controller.setOfficerRoleFilter('student'),
                      ),
                      InkWell(
                        onTap: () => isScannerOpen.value = !scanning,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: scanning ? _rewardGreen : _rewardGreen.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: scanning ? _rewardGreen : _rewardGreen.withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.qr_scan_2_line,
                                size: 13,
                                color: scanning ? Colors.white : _rewardGreen,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                AppHelper.translate('scan_student_id_btn'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: scanning ? Colors.white : _rewardGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),

              Obx(() {
                if (!isScannerOpen.value) return const SizedBox.shrink();
                return Container(
                  height: 155,
                  margin: const EdgeInsets.fromLTRB(18, 8, 18, 2),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _rewardGreen.withOpacity(0.5)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      MobileScanner(
                        onDetect: (capture) {
                          if (capture.barcodes.isEmpty) return;
                          final raw = capture.barcodes.first.rawValue?.trim() ?? '';
                          if (raw.isEmpty) return;
                          final now = DateTime.now();
                          if (raw == lastCode && lastTime != null && now.difference(lastTime!).inSeconds < 2) {
                            return;
                          }
                          lastCode = raw;
                          lastTime = now;
                          controller.addOfficerByBarcode(raw);
                        },
                      ),
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          border: Border.all(color: _rewardGreen, width: 1.8),
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            AppHelper.translate(
                              'scan_student_card_to_add_officer',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: controller.officerSearchController,
                    onChanged: controller.searchTeachersAndStaff,
                    style: const TextStyle(fontSize: 11.5),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate(
                        'search_officer_name_class_nisn_hint',
                      ),
                      hintStyle: TextStyle(fontSize: 11, color: textSub),
                      prefixIcon: Icon(
                        Remix.search_line,
                        size: 14,
                        color: textSub,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: inputBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: borderColor),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Obx(() {
                  if (controller.isFetchingOfficers.value) {
                    return const Center(child: LoadingAnimationWidget());
                  }
                  final list = controller.filteredOfficerCandidates;
                  if (list.isEmpty) {
                    return Center(
                      child: Text(
                        AppHelper.translate("no_data_found"),
                        style: TextStyle(fontSize: 11.5, color: textSub),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 6,
                    ),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (_, idx) {
                      final candidate = list[idx];
                      final uid = candidate.id;
                      return Obx(() {
                        final isSelected = controller.selectedOfficerIds.contains(uid);
                        final currentLevel = controller.getOfficerLevel(uid);
                        final isRecapLevel = currentLevel == CustomAttendanceSessionModel.officerLevelScanAndRecap;
                        final roleColor = candidate.isStudent ? _rewardGreen : primaryColor;

                        return InkWell(
                          onTap: () => controller.toggleOfficerCandidateSelection(candidate),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                  size: 16,
                                  color: isSelected ? roleColor : textSub,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        candidate.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                          color: textMain,
                                        ),
                                      ),
                                      if (candidate.subtitle.isNotEmpty)
                                        Text(
                                          candidate.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: textSub,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSelected) ...[
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => controller.toggleOfficerLevel(uid),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isRecapLevel
                                            ? _pointPurple.withOpacity(0.10)
                                            : const Color(
                                                0xFF3B82F6,
                                              ).withOpacity(0.10),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isRecapLevel
                                              ? _pointPurple.withOpacity(0.35)
                                              : const Color(
                                                  0xFF3B82F6,
                                                ).withOpacity(0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isRecapLevel ? Remix.shield_check_line : Remix.qr_scan_2_line,
                                            size: 11,
                                            color: isRecapLevel ? _pointPurple : const Color(0xFF3B82F6),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            isRecapLevel
                                                ? AppHelper.translate(
                                                    'officer_level_scan_and_recap_short',
                                                  )
                                                : AppHelper.translate(
                                                    'officer_level_scan_only_short',
                                                  ),
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w500,
                                              color: isRecapLevel ? _pointPurple : const Color(0xFF3B82F6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: roleColor.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    candidate.isStudent
                                        ? AppHelper.translate(
                                            'student',
                                          ).toUpperCase()
                                        : candidate.role.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w500,
                                      color: roleColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      });
                    },
                  );
                }),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  8,
                  18,
                  MediaQuery.of(modalCtx).padding.bottom + 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(modalCtx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Obx(
                      () => Text(
                        "${AppHelper.translate("done")} (${controller.selectedOfficerIds.length} ${AppHelper.translate('officer')})",
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleFilterPill({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color primaryColor,
    required Color borderColor,
    required Color inputBg,
    required Color textMain,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.11) : inputBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: isSelected ? primaryColor : textSub),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? primaryColor : textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TOP GROUPING TAB BAR (1. INFO & JADWAL | 2. PESERTA & PETUGAS | 3. PERIZINAN & POIN)
  // ===========================================================================
  Widget _buildTopFormGroupingBar({
    required bool isDesktop,
    required Color primaryColor,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final active = controller.activeFormTab.value;
      final officerCount = controller.selectedOfficerIds.length;
      final ptEnabled = controller.enablePoints.value;

      return Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: inputBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFormTabButton(
                      id: 'general_schedule',
                      label: AppHelper.translate('custom_form_tab_info_schedule'),
                      icon: Remix.calendar_event_line,
                      accentColor: primaryColor,
                      isSelected: active == 'general_schedule',
                      textMain: textMain,
                      textSub: textSub,
                    ),
                    const SizedBox(width: 5),
                    _buildFormTabButton(
                      id: 'participants_officers',
                      label: AppHelper.translate('custom_form_tab_participants_officers'),
                      icon: Remix.shield_user_line,
                      accentColor: const Color(0xFF3B82F6),
                      isSelected: active == 'participants_officers',
                      badgeText: officerCount > 0 ? '$officerCount' : null,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                    const SizedBox(width: 5),
                    _buildFormTabButton(
                      id: 'permission_points',
                      label: AppHelper.translate('custom_form_tab_permission_points'),
                      icon: Remix.medal_2_line,
                      accentColor: _pointPurple,
                      isSelected: active == 'permission_points',
                      badgeText: ptEnabled ? AppHelper.translate('active') : AppHelper.translate('off_label'),
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: AppHelper.translate('custom_point_guide_btn'),
              child: InkWell(
                onTap: () => _showCustomPointGuideDialog(),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 9 : 7,
                    vertical: 6.5,
                  ),
                  decoration: BoxDecoration(
                    color: _pointPurple.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _pointPurple.withOpacity(0.28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.question_line,
                        size: 14,
                        color: _pointPurple,
                      ),
                      if (isDesktop) ...[
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate('custom_point_guide_btn'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: _pointPurple,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildFormTabButton({
    required String id,
    required String label,
    required IconData icon,
    required Color accentColor,
    required bool isSelected,
    required Color textMain,
    required Color textSub,
    String? badgeText,
  }) {
    return InkWell(
      onTap: () => controller.activeFormTab.value = id,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? accentColor.withOpacity(0.32) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? accentColor : textSub,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? accentColor : textMain.withOpacity(0.75),
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final isEdit = widget.existingSession != null;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color scaffoldBg = isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final Color inputBg = isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSub = isDark ? Colors.white60 : const Color(0xFF64748B);

    // -------------------------------------------------------------------------
    // TAB 1: INFO KEGIATAN, FREKUENSI JADWAL, JAM & TOLERANSI
    // -------------------------------------------------------------------------
    Widget buildGeneralAndScheduleTab() {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isEdit) ...[
            Text(
              AppHelper.translate("quick_activity_templates"),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: textSub,
              ),
            ),
            const SizedBox(height: 7),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildPresetChip(
                    label: AppHelper.translate("preset_dzuhur_prayer"),
                    icon: Remix.sparkling_line,
                    color: _rewardGreen,
                    onTap: () => controller.applyPreset('dzuhur'),
                  ),
                  const SizedBox(width: 7),
                  _buildPresetChip(
                    label: AppHelper.translate("preset_dhuha_prayer"),
                    icon: Remix.sun_line,
                    color: const Color(0xFFF59E0B),
                    onTap: () => controller.applyPreset('dhuha'),
                  ),
                  const SizedBox(width: 7),
                  _buildPresetChip(
                    label: AppHelper.translate("preset_morning_assembly"),
                    icon: Remix.flag_line,
                    color: const Color(0xFF3B82F6),
                    onTap: () => controller.applyPreset('morning_assembly'),
                  ),
                  const SizedBox(width: 7),
                  _buildPresetChip(
                    label: AppHelper.translate("extracurricular_club"),
                    icon: Remix.medal_line,
                    color: _pointPurple,
                    onTap: () => controller.applyPreset('extracurricular'),
                  ),
                  const SizedBox(width: 7),
                  _buildPresetChip(
                    label: AppHelper.translate("special_event_seminar"),
                    icon: Remix.calendar_event_line,
                    color: primaryColor,
                    onTap: () => controller.applyPreset('seminar'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Divider(color: borderColor, height: 1),
            const SizedBox(height: 14),
          ],

          _buildDropdownField(
            AppHelper.translate("activity_category"),
            controller.selectedCategory,
            [
              DropdownMenuItem(
                value: 'prayer',
                child: Text(AppHelper.translate("prayer_worship")),
              ),
              DropdownMenuItem(
                value: 'routine',
                child: Text(AppHelper.translate("daily_habit_routine")),
              ),
              DropdownMenuItem(
                value: 'extracurricular',
                child: Text(AppHelper.translate("extracurricular_club")),
              ),
              DropdownMenuItem(
                value: 'event',
                child: Text(AppHelper.translate("special_event_seminar")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),
          const SizedBox(height: 12),

          Text(
            AppHelper.translate("event_title"),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 38,
            child: TextField(
              controller: controller.titleController,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: textMain,
              ),
              decoration: AppDecoration.customInputDecoration(
                context,
                hintText: AppHelper.translate("event_title_hint"),
                borderRadius: 8,
                bgColor: inputBg,
              ),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            AppHelper.translate("description_optional"),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: controller.descriptionController,
            maxLines: 2,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: textMain,
            ),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate("event_desc_hint"),
              borderRadius: 8,
              bgColor: inputBg,
            ),
          ),

          const SizedBox(height: 14),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 14),

          // Frekuensi Jadwal
          Row(
            children: [
              Expanded(
                child: Text(
                  AppHelper.translate("schedule_frequency"),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
              ),
              if (isEdit)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.lock_2_line,
                        size: 11,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('schedule_type_locked'),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.amber.shade300 : Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Obx(() {
            final currentType = controller.scheduleType.value;
            return Opacity(
              opacity: isEdit ? 0.65 : 1.0,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildModeSelectorTile(
                          title: AppHelper.translate("one_time_event"),
                          subtitle: AppHelper.translate(
                            "single_date_event_desc",
                          ),
                          icon: Remix.calendar_check_line,
                          isSelected: currentType == 'single',
                          primaryColor: primaryColor,
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                          onTap: () => controller.setScheduleType('single'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildModeSelectorTile(
                          title: AppHelper.translate("date_range"),
                          subtitle: AppHelper.translate("multi_day_event_desc"),
                          icon: Remix.calendar_2_line,
                          isSelected: currentType == 'date_range',
                          primaryColor: primaryColor,
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                          onTap: () => controller.setScheduleType('date_range'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  _buildModeSelectorTile(
                    title: AppHelper.translate("recurring_schedule"),
                    subtitle: AppHelper.translate("recurring_schedule_desc"),
                    icon: Remix.repeat_line,
                    isSelected: currentType == 'recurring',
                    primaryColor: primaryColor,
                    inputBg: inputBg,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                    onTap: () => controller.setScheduleType('recurring'),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),

          Obx(() {
            final currentType = controller.scheduleType.value;
            if (currentType == 'single') {
              return _buildDateField(
                label: AppHelper.translate("execution_date"),
                dateValue: controller.selectedDate.value,
                onTap: () => _pickDate(isEndDate: false),
                inputBg: inputBg,
                borderColor: borderColor,
                textMain: textMain,
                textSub: textSub,
              );
            }

            if (currentType == 'date_range') {
              return Row(
                children: [
                  Expanded(
                    child: _buildDateField(
                      label: AppHelper.translate("start_date"),
                      dateValue: controller.selectedDate.value,
                      onTap: () => _pickDate(isEndDate: false),
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildDateField(
                      label: AppHelper.translate("end_date"),
                      dateValue: controller.selectedEndDate.value,
                      onTap: () => _pickDate(isEndDate: true),
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("select_active_days"),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: CustomAttendanceFormController.weekDaysList.map((
                    day,
                  ) {
                    final dayId = day['id']!;
                    final label = AppHelper.translate(day['labelKey']!);
                    final displayLabel = label == day['labelKey'] ? day['fallback']! : label;
                    final isSelected = controller.recurringDays.contains(dayId);

                    return InkWell(
                      onTap: () => controller.toggleRecurringDay(dayId),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6.5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryColor.withOpacity(0.11) : inputBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
                          ),
                        ),
                        child: Text(
                          displayLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                            color: isSelected ? primaryColor : textSub,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          }),
          const SizedBox(height: 12),

          // Jam Mulai & Jam Selesai
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("start_time"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildTimeTrigger(
                      isStart: true,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("end_time"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildTimeTrigger(
                      isStart: false,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 14),

          // Toleransi Waktu Kegiatan
          Text(
            AppHelper.translate("special_event_time_tolerance"),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            AppHelper.translate("leave_blank_for_daily_hours"),
            style: TextStyle(fontSize: 10.5, color: textSub),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _rewardGreen.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _rewardGreen.withOpacity(0.14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Remix.login_circle_line,
                      size: 14.5,
                      color: _rewardGreen,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("check_in_tolerance"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: _rewardGreen,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildNumberField(
                        AppHelper.translate("open_initial_engine"),
                        controller.checkInEarlyToleranceCtrl,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textSub: textSub,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildNumberField(
                        AppHelper.translate("late_boundary"),
                        controller.checkInLateToleranceCtrl,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textSub: textSub,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Obx(() {
            if (!controller.requireCheckOut.value) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF43F5E).withOpacity(0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFF43F5E).withOpacity(0.14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Remix.logout_circle_line,
                          size: 14.5,
                          color: Color(0xFFF43F5E),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate("check_out_tolerance"),
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFF43F5E),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNumberField(
                            AppHelper.translate("early_leave_boundary"),
                            controller.checkOutEarlyToleranceCtrl,
                            inputBg: inputBg,
                            borderColor: borderColor,
                            textSub: textSub,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildNumberField(
                            AppHelper.translate("machine_deadline"),
                            controller.checkOutLateToleranceCtrl,
                            inputBg: inputBg,
                            borderColor: borderColor,
                            textSub: textSub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          if (widget.existingSession != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("close_attendance_session"),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          AppHelper.translate(
                            "student_cannot_attend_if_enabled",
                          ),
                          style: TextStyle(fontSize: 10, color: textSub),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 22,
                    child: Transform.scale(
                      scale: 0.74,
                      child: Obx(
                        () => Switch(
                          value: controller.isClose.value,
                          onChanged: (val) => controller.isClose.value = val,
                          activeColor: Colors.white,
                          activeTrackColor: Colors.red.withOpacity(0.8),
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: Theme.of(
                            context,
                          ).dividerColor.withOpacity(0.15),
                          trackOutlineColor: WidgetStateProperty.all(
                            Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    }

    // -------------------------------------------------------------------------
    // TAB 2: PESERTA, METODE SCAN, PETUGAS ABSEN & VERIFIKASI WAJAH
    // -------------------------------------------------------------------------
    Widget buildParticipantsAndOfficersTab() {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDropdownField(
            AppHelper.translate("qr_scan_method"),
            controller.scanMethod,
            [
              DropdownMenuItem(
                value: 'both',
                child: Text(AppHelper.translate("scan_method_both")),
              ),
              DropdownMenuItem(
                value: 'student_scan',
                child: Text(AppHelper.translate("scan_method_student_only")),
              ),
              DropdownMenuItem(
                value: 'teacher_scan',
                child: Text(AppHelper.translate("scan_method_teacher_only")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.arrow_left_right_line,
                  size: 15,
                  color: primaryColor,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("require_check_out_scan"),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        AppHelper.translate("require_check_out_scan_desc"),
                        style: TextStyle(fontSize: 10, color: textSub),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 22,
                  child: Transform.scale(
                    scale: 0.74,
                    child: Obx(
                      () => Switch(
                        value: controller.requireCheckOut.value,
                        onChanged: (val) => controller.requireCheckOut.value = val,
                        activeColor: Colors.white,
                        activeTrackColor: primaryColor,
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: Theme.of(
                          context,
                        ).dividerColor.withOpacity(0.18),
                        trackOutlineColor: WidgetStateProperty.all(
                          Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _buildDropdownField(
            AppHelper.translate("target_participants"),
            controller.selectedParticipant,
            [
              DropdownMenuItem(
                value: 'all',
                child: Text(AppHelper.translate("everyone_label")),
              ),
              DropdownMenuItem(
                value: 'teacher',
                child: Text(AppHelper.translate("only_teachers")),
              ),
              DropdownMenuItem(
                value: 'student',
                child: Text(AppHelper.translate("only_students")),
              ),
              DropdownMenuItem(
                value: 'selected_groups',
                child: Text(AppHelper.translate("specific_class")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),

          Obx(() {
            if (controller.selectedParticipant.value != 'selected_groups') {
              return const SizedBox.shrink();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate("select_involved_classes"),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
                const SizedBox(height: 7),
                if (controller.isFetchingClasses.value)
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(
                      height: 18,
                      width: 18,
                      child: LoadingAnimationWidget(),
                    ),
                  )
                else if (controller.availableClasses.isEmpty)
                  Text(
                    AppHelper.translate("no_classes_available"),
                    style: TextStyle(fontSize: 11, color: textSub),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: controller.availableClasses.map((cls) {
                      final String clsId = cls['id']?.toString() ?? '';
                      final isSelected = controller.selectedClassIds.contains(
                        clsId,
                      );
                      return InkWell(
                        onTap: () => controller.toggleTargetClassSelection(clsId),
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withOpacity(0.11) : inputBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSelected ? Remix.check_line : Remix.add_line,
                                size: 12.5,
                                color: isSelected ? primaryColor : textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                cls['name'] ?? '',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  color: isSelected ? primaryColor : textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            );
          }),

          const SizedBox(height: 14),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 14),

          // Petugas Absen Kegiatan
          _buildOfficersAndLevelsSection(
            context,
            primaryColor: primaryColor,
            cardBg: cardBg,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
            textSub: textSub,
          ),

          // Verifikasi Wajah Mandiri per Kegiatan & per Kelas
          Obx(() {
            if (controller.selectedParticipant.value == 'teacher') {
              return const SizedBox.shrink();
            }

            final bool isFacialActive = controller.enableFacial.value;
            final String targetMode = controller.facialTargetMode.value;
            final List<Map<String, dynamic>> facialClassPool = controller.availableFacialClasses;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 14),
                Divider(color: borderColor, height: 1),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isFacialActive ? primaryColor.withOpacity(0.04) : inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isFacialActive ? primaryColor.withOpacity(0.28) : borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6.5),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Remix.emotion_happy_line,
                              size: 15,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate(
                                    'event_facial_recognition_title',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  AppHelper.translate(
                                    'event_facial_recognition_desc',
                                  ),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 22,
                            child: Transform.scale(
                              scale: 0.74,
                              child: Switch(
                                value: isFacialActive,
                                onChanged: (val) => controller.enableFacial.value = val,
                                activeColor: Colors.white,
                                activeTrackColor: primaryColor,
                                inactiveThumbColor: Colors.white,
                                inactiveTrackColor: Theme.of(
                                  context,
                                ).dividerColor.withOpacity(0.18),
                                trackOutlineColor: WidgetStateProperty.all(
                                  Colors.transparent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isFacialActive) ...[
                        const SizedBox(height: 10),
                        Divider(color: borderColor, height: 1),
                        const SizedBox(height: 10),
                        Text(
                          AppHelper.translate(
                            'facial_verification_class_scope',
                          ),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            Expanded(
                              child: _buildModeSelectorTile(
                                title: AppHelper.translate(
                                  "all_participating_classes",
                                ),
                                subtitle: AppHelper.translate(
                                  "all_event_participant_students",
                                ),
                                icon: Remix.team_line,
                                isSelected: targetMode == 'all',
                                primaryColor: primaryColor,
                                inputBg: cardBg,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                                onTap: () {
                                  controller.facialTargetMode.value = 'all';
                                  controller.facialEnabledClassIds.clear();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildModeSelectorTile(
                                title: AppHelper.translate(
                                  "select_specific_classes",
                                ),
                                subtitle: AppHelper.translate(
                                  "only_selected_classes",
                                ),
                                icon: Remix.community_line,
                                isSelected: targetMode == 'selected',
                                primaryColor: primaryColor,
                                inputBg: cardBg,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                                onTap: () => controller.facialTargetMode.value = 'selected',
                              ),
                            ),
                          ],
                        ),
                        if (targetMode == 'selected') ...[
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                "${AppHelper.translate('select_classes')} (${controller.facialEnabledClassIds.length} ${AppHelper.translate('selected')})",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: textSub,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: controller.selectAllFacialClasses,
                                    child: Text(
                                      AppHelper.translate('select_all'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    onTap: controller.clearFacialClasses,
                                    child: Text(
                                      AppHelper.translate('reset'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: textSub,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          if (facialClassPool.isEmpty)
                            Text(
                              controller.selectedParticipant.value == 'selected_groups'
                                  ? AppHelper.translate(
                                      'select_participating_classes_above_first',
                                    )
                                  : AppHelper.translate("no_classes_available"),
                              style: TextStyle(fontSize: 10.5, color: textSub),
                            )
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: facialClassPool.map((cls) {
                                final String cId = cls['id']?.toString() ?? '';
                                final bool isSelected = controller.facialEnabledClassIds.contains(cId);
                                return InkWell(
                                  onTap: () => controller.toggleFacialClassSelection(cId),
                                  borderRadius: BorderRadius.circular(8),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected ? primaryColor.withOpacity(0.12) : cardBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isSelected ? Remix.checkbox_circle_fill : Remix.add_line,
                                          size: 12.5,
                                          color: isSelected ? primaryColor : textSub,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          cls['name'] ?? '',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                            color: isSelected ? primaryColor : textSub,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      );
    }

    // -------------------------------------------------------------------------
    // TAB 3: PERIZINAN KEGIATAN, IZIN HAID, & SISTEM POIN KEGIATAN (+ / -)
    // -------------------------------------------------------------------------
    Widget buildPermissionAndPointsTab() {
      return Obx(() {
        final bool isPermEnabled = controller.enableCustomPermission.value;
        final bool isMenstruationEnabled = controller.enableMenstruationPermit.value;
        final bool isSyncInstEnabled = controller.syncInstitutionPermission.value;
        final bool isPointActive = controller.enablePoints.value;
        final bool exemptFullDay = controller.exemptIfAbsentFullDayInDaily.value;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Kartu 1: Pengaturan Poin Kegiatan, Deteksi Bolos & Streak Reward ──
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: isPointActive ? _pointPurple.withOpacity(0.035) : inputBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isPointActive ? _pointPurple.withOpacity(0.28) : borderColor,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Rata Atas (CrossAxisAlignment.start) + Tombol Panduan Icon-only di Mobile
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6.5),
                        decoration: BoxDecoration(
                          color: _pointPurple.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Remix.medal_2_line,
                          size: 15,
                          color: _pointPurple,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate(
                                'custom_activity_point_settings_title',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              AppHelper.translate(
                                'custom_activity_point_settings_desc',
                              ),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: textSub,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: AppHelper.translate('custom_point_guide_btn'),
                        child: InkWell(
                          onTap: () => _showCustomPointGuideDialog(),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isDesktop ? 8 : 6,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _pointPurple.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: _pointPurple.withOpacity(0.24),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Remix.question_line,
                                  size: 13.5,
                                  color: _pointPurple,
                                ),
                                if (isDesktop) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate(
                                      'custom_point_guide_btn',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: _pointPurple,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 22,
                        child: Transform.scale(
                          scale: 0.74,
                          child: Switch(
                            value: isPointActive,
                            onChanged: (val) => controller.enablePoints.value = val,
                            activeColor: Colors.white,
                            activeTrackColor: _pointPurple,
                            inactiveThumbColor: Colors.white,
                            inactiveTrackColor: Theme.of(
                              context,
                            ).dividerColor.withOpacity(0.18),
                            trackOutlineColor: WidgetStateProperty.all(
                              Colors.transparent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isPointActive) ...[
                    const SizedBox(height: 11),
                    Divider(color: borderColor, height: 1),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildDecimalPointField(
                            AppHelper.translate(
                              'skipping_activity_point_label',
                            ),
                            controller.absentPointCtrl,
                            inputBg: cardBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDecimalPointField(
                            AppHelper.translate('late_activity_point_label'),
                            controller.latePointCtrl,
                            inputBg: cardBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ),
                      ],
                    ),
                    if (controller.requireCheckOut.value) ...[
                      const SizedBox(height: 9),
                      _buildDecimalPointField(
                        AppHelper.translate('early_leave_activity_point_label'),
                        controller.earlyLeavePointCtrl,
                        inputBg: cardBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                    ],
                    const SizedBox(height: 10),

                    // Pembebasan Otomatis Jika Alpa Seharian Penuh di Daily Attendance
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8.5,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Remix.shield_check_line,
                                  size: 14.5,
                                  color: _rewardGreen,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate(
                                        'exempt_if_absent_full_day_title',
                                      ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: textMain,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      AppHelper.translate(
                                        'exempt_if_absent_full_day_desc',
                                      ),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: textSub,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: 20,
                                child: Transform.scale(
                                  scale: 0.72,
                                  child: Switch(
                                    value: exemptFullDay,
                                    onChanged: (val) => controller.exemptIfAbsentFullDayInDaily.value = val,
                                    activeColor: Colors.white,
                                    activeTrackColor: _rewardGreen,
                                    inactiveThumbColor: Colors.white,
                                    inactiveTrackColor: Theme.of(
                                      context,
                                    ).dividerColor.withOpacity(0.18),
                                    trackOutlineColor: WidgetStateProperty.all(
                                      Colors.transparent,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!exemptFullDay) ...[
                            const SizedBox(height: 9),
                            _buildDecimalPointField(
                              AppHelper.translate(
                                'absent_full_day_custom_point_label',
                              ),
                              controller.absentFullDayCustomPointCtrl,
                              inputBg: inputBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 11),
                    Divider(color: borderColor, height: 1),
                    const SizedBox(height: 10),

                    // Bagian Poin Positif (+) & Streak Reward Kegiatan / Sholat
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Remix.award_line,
                            size: 14.5,
                            color: _rewardGreen,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate(
                                  'custom_activity_reward_and_streak_title',
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _rewardGreen,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                AppHelper.translate(
                                  'custom_activity_reward_and_streak_desc',
                                ),
                                style: TextStyle(fontSize: 10, color: textSub),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 20,
                          child: Transform.scale(
                            scale: 0.72,
                            child: Switch(
                              value: controller.enableRewardPoints.value,
                              onChanged: (v) => controller.enableRewardPoints.value = v,
                              activeColor: Colors.white,
                              activeTrackColor: _rewardGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (controller.enableRewardPoints.value) ...[
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDecimalPointField(
                              AppHelper.translate(
                                'on_time_activity_reward_point_label',
                              ),
                              controller.onTimePresentRewardPointCtrl,
                              inputBg: cardBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                              accentColor: _rewardGreen,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildDecimalPointField(
                              AppHelper.translate(
                                'streak_activity_reward_point_label',
                              ),
                              controller.streakRewardPointCtrl,
                              inputBg: cardBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                              accentColor: _rewardGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: _buildNumberField(
                              AppHelper.translate(
                                'streak_target_sessions_label',
                              ),
                              controller.streakTargetSessionsCtrl,
                              inputBg: cardBg,
                              borderColor: borderColor,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      AppHelper.translate(
                                        'freeze_streak_on_menstruation_label',
                                      ),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w400,
                                        color: textMain,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 20,
                                    child: Transform.scale(
                                      scale: 0.68,
                                      child: Switch(
                                        value: controller.freezeStreakOnMenstruationAndDispensation.value,
                                        onChanged: (v) => controller.freezeStreakOnMenstruationAndDispensation.value = v,
                                        activeColor: Colors.white,
                                        activeTrackColor: _rewardGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── Kartu 2: Pengaturan Perizinan Kegiatan & Izin Haid ──────
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: isPermEnabled ? primaryColor.withOpacity(0.035) : inputBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isPermEnabled ? primaryColor.withOpacity(0.26) : borderColor,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6.5),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Remix.file_shield_2_line,
                          size: 15,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate(
                                'custom_activity_permission_and_sync_title',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              AppHelper.translate(
                                'custom_activity_permission_and_sync_desc',
                              ),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: textSub,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 22,
                        child: Transform.scale(
                          scale: 0.74,
                          child: Switch(
                            value: isPermEnabled,
                            onChanged: (val) => controller.enableCustomPermission.value = val,
                            activeColor: Colors.white,
                            activeTrackColor: primaryColor,
                            inactiveThumbColor: Colors.white,
                            inactiveTrackColor: Theme.of(
                              context,
                            ).dividerColor.withOpacity(0.18),
                            trackOutlineColor: WidgetStateProperty.all(
                              Colors.transparent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isPermEnabled) ...[
                    const SizedBox(height: 11),
                    Divider(color: borderColor, height: 1),
                    const SizedBox(height: 10),

                    // Opsi 1: Sinkronisasi Perizinan Institusi (Seharian Penuh)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Remix.links_line,
                            size: 14.5,
                            color: primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate(
                                    'sync_school_daily_and_slot_permission_title',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: textMain,
                                  ),
                                ),
                                Text(
                                  AppHelper.translate(
                                    'sync_school_daily_and_slot_permission_desc',
                                  ),
                                  style: TextStyle(fontSize: 10, color: textSub),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 20,
                            child: Transform.scale(
                              scale: 0.72,
                              child: Switch(
                                value: isSyncInstEnabled,
                                onChanged: (val) => controller.syncInstitutionPermission.value = val,
                                activeColor: Colors.white,
                                activeTrackColor: primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Opsi 2: Izin Haid / Halangan Ibadah
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8.5,
                      ),
                      decoration: BoxDecoration(
                        color: isMenstruationEnabled ? _roseColor.withOpacity(0.05) : cardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isMenstruationEnabled ? _roseColor.withOpacity(0.32) : borderColor,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Remix.heart_pulse_line,
                                size: 14.5,
                                color: _roseColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate(
                                        'enable_menstruation_permit_title',
                                      ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: textMain,
                                      ),
                                    ),
                                    Text(
                                      AppHelper.translate(
                                        'enable_menstruation_permit_desc',
                                      ),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: textSub,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: 20,
                                child: Transform.scale(
                                  scale: 0.72,
                                  child: Switch(
                                    value: isMenstruationEnabled,
                                    onChanged: (val) => controller.enableMenstruationPermit.value = val,
                                    activeColor: Colors.white,
                                    activeTrackColor: _roseColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isMenstruationEnabled) ...[
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppHelper.translate(
                                      'default_menstruation_duration_days_label',
                                    ),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w400,
                                      color: textMain,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 86,
                                  height: 32,
                                  child: TextField(
                                    controller: controller.defaultMenstruationDaysCtrl,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: textMain,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: "7",
                                      suffixText: AppHelper.translate(
                                        'days_label',
                                      ),
                                      suffixStyle: TextStyle(
                                        fontSize: 9.5,
                                        color: textSub,
                                      ),
                                      filled: true,
                                      fillColor: cardBg,
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(7),
                                        borderSide: BorderSide(
                                          color: borderColor,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(7),
                                        borderSide: BorderSide(
                                          color: borderColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    if (widget.existingSession != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CustomAttendancePermissionListScreen(
                                  session: widget.existingSession!,
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Remix.file_list_3_line,
                            size: 14,
                            color: primaryColor,
                          ),
                          label: Text(
                            AppHelper.translate(
                              'open_student_permission_list_and_stats_btn',
                            ),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: primaryColor,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            side: BorderSide(
                              color: primaryColor.withOpacity(0.32),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        );
      });
    }

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEdit ? AppHelper.translate("edit_event") : AppHelper.translate("create_event_attendance_session"),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: textMain,
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 22 : 16).copyWith(
                  bottom: MediaQuery.of(context).padding.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── 1. Top Grouping Navigation Bar ────────────────────
                    _buildTopFormGroupingBar(
                      isDesktop: isDesktop,
                      primaryColor: primaryColor,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                    const SizedBox(height: 14),

                    // ── 2. Grouped Content (Offstage menghindari ruang kosong) ──
                    Obx(() {
                      final activeTab = controller.activeFormTab.value;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Offstage(
                            offstage: activeTab != 'general_schedule',
                            child: buildGeneralAndScheduleTab(),
                          ),
                          Offstage(
                            offstage: activeTab != 'participants_officers',
                            child: buildParticipantsAndOfficersTab(),
                          ),
                          Offstage(
                            offstage: activeTab != 'permission_points',
                            child: buildPermissionAndPointsTab(),
                          ),
                        ],
                      );
                    }),

                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: Obx(
                        () => DynamicButton(
                          onTap: controller.isSaving.value ? null : () => controller.saveSession(),
                          backgroundColor: primaryColor,
                          hoverColor: primaryColor.withOpacity(0.85),
                          borderRadius: BorderRadius.circular(10),
                          isLoading: controller.isSaving.value,
                          builder: (isHovered) {
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  isEdit
                                      ? AppHelper.translate(
                                          "update_event_session",
                                        )
                                      : AppHelper.translate(
                                          "save_event_session",
                                        ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Remix.check_line,
                                  color: Colors.white,
                                  size: 15,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Bagian Pemilihan Petugas Kegiatan (Guru, Staf, & Siswa) beserta Level Akses masing-masing
  Widget _buildOfficersAndLevelsSection(
    BuildContext context, {
    required Color primaryColor,
    required Color cardBg,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    const Color colorScanOnly = Color(0xFF3B82F6);
    const Color colorRecap = Color(0xFF8B5CF6);
    const Color colorStudent = Color(0xFF10B981);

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
                  Text(
                    AppHelper.translate(
                      'supervising_teacher_or_student_officer_title',
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    AppHelper.translate(
                      'supervising_teacher_or_student_officer_desc',
                    ),
                    style: TextStyle(fontSize: 10, color: textSub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => _showOfficerPickerBottomSheet(
                context,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                borderColor: borderColor,
                inputBg: inputBg,
              ),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: primaryColor.withOpacity(0.28)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.user_add_line, size: 13, color: primaryColor),
                    const SizedBox(width: 5),
                    Text(
                      AppHelper.translate('add_officer'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Obx(() {
          if (controller.selectedOfficerIds.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(Remix.shield_user_line, size: 14.5, color: textSub),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppHelper.translate('no_custom_officer_assigned_hint'),
                      style: TextStyle(fontSize: 10.5, color: textSub),
                    ),
                  ),
                ],
              ),
            );
          }

          final scanOnlyCount = controller.scanOnlyOfficersCount;
          final recapCount = controller.recapOfficersCount;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7.5,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: colorScanOnly.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: colorScanOnly.withOpacity(0.24),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Remix.qr_scan_2_line,
                          size: 11.5,
                          color: colorScanOnly,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          "${AppHelper.translate('officer_level_scan_only')}: $scanOnlyCount",
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: colorScanOnly,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7.5,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: colorRecap.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colorRecap.withOpacity(0.24)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Remix.file_list_3_line,
                          size: 11.5,
                          color: colorRecap,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          "${AppHelper.translate('officer_level_scan_and_recap')}: $recapCount",
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: colorRecap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              ...controller.selectedOfficerIds.map((uid) {
                final name = controller.selectedOfficerNamesMap[uid] ?? AppHelper.translate('officer');
                final role = controller.getOfficerRole(uid);
                final isStudent = role == 'student';
                final className = controller.getOfficerClassName(uid);
                final level = controller.getOfficerLevel(uid);
                final isRecap = level == CustomAttendanceSessionModel.officerLevelScanAndRecap;
                final badgeColor = isStudent ? colorStudent : primaryColor;

                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7.5,
                  ),
                  decoration: BoxDecoration(
                    color: inputBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isRecap ? colorRecap.withOpacity(0.30) : borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5.5),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              isStudent ? Remix.graduation_cap_line : Remix.user_star_line,
                              size: 13,
                              color: badgeColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  isStudent ? "${AppHelper.translate('student')}${(className != null && className.isNotEmpty) ? ' • $className' : ''}" : (role == 'staff' ? 'Staff' : AppHelper.translate('teacher')),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w500,
                                    color: badgeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => controller.removeOfficerById(uid),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: Icon(
                                Remix.close_line,
                                size: 14.5,
                                color: textSub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => controller.setOfficerLevel(
                                uid,
                                CustomAttendanceSessionModel.officerLevelScanOnly,
                              ),
                              borderRadius: BorderRadius.circular(7),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                  horizontal: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: !isRecap ? colorScanOnly.withOpacity(0.11) : cardBg,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: !isRecap ? colorScanOnly.withOpacity(0.42) : borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Remix.qr_scan_2_line,
                                      size: 11.5,
                                      color: !isRecap ? colorScanOnly : textSub,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        AppHelper.translate(
                                          'officer_level_scan_only',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: !isRecap ? FontWeight.w600 : FontWeight.w400,
                                          color: !isRecap ? colorScanOnly : textSub,
                                        ),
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
                              onTap: () => controller.setOfficerLevel(
                                uid,
                                CustomAttendanceSessionModel.officerLevelScanAndRecap,
                              ),
                              borderRadius: BorderRadius.circular(7),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                  horizontal: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isRecap ? colorRecap.withOpacity(0.11) : cardBg,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: isRecap ? colorRecap.withOpacity(0.42) : borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Remix.shield_check_line,
                                      size: 11.5,
                                      color: isRecap ? colorRecap : textSub,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        AppHelper.translate(
                                          'officer_level_scan_and_recap',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: isRecap ? FontWeight.w600 : FontWeight.w400,
                                          color: isRecap ? colorRecap : textSub,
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
                    ],
                  ),
                );
              }),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildDateField({
    required String label,
    required DateTime? dateValue,
    required VoidCallback onTap,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 5),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    dateValue != null ? DateFormat('dd MMM yyyy').format(dateValue) : AppHelper.translate("select_date"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: dateValue != null ? textMain : textSub,
                    ),
                  ),
                ),
                Icon(Remix.calendar_line, size: 14.5, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresetChip({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSelectorTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required Color primaryColor,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.08) : inputBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? primaryColor.withOpacity(0.4) : borderColor,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: isSelected ? primaryColor : textSub),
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
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? primaryColor : textMain,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, color: textSub),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownField(
    String label,
    RxString rxValue,
    List<DropdownMenuItem<String>> items, {
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 5),
        Obx(
          () => Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: rxValue.value,
                isExpanded: true,
                icon: Icon(Remix.arrow_down_s_line, size: 15, color: textSub),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: textMain,
                ),
                dropdownColor: Theme.of(context).cardColor,
                items: items,
                onChanged: (val) {
                  if (val != null) {
                    rxValue.value = val;
                    if (val != 'selected_groups') {
                      controller.selectedClassIds.clear();
                    }
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeTrigger({
    required bool isStart,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final time = isStart ? controller.startTime.value : controller.endTime.value;
      final timeStr = time != null ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}' : '--:--';

      return InkWell(
        onTap: () => _pickTime(isStart),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: time != null ? FontWeight.w500 : FontWeight.normal,
                  color: time != null ? textMain : textSub,
                ),
              ),
              Icon(Remix.time_line, size: 14.5, color: textSub),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildNumberField(
    String label,
    TextEditingController ctrl, {
    required Color inputBg,
    required Color borderColor,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: textSub,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 36,
          child: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
            decoration:
                AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate("default_label"),
                  borderRadius: 7,
                  bgColor: inputBg,
                ).copyWith(
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      AppHelper.translate("min_label"),
                      style: TextStyle(
                        color: textSub,
                        fontWeight: FontWeight.w500,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 0,
                    minHeight: 0,
                  ),
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildDecimalPointField(
    String label,
    TextEditingController ctrl, {
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    Color accentColor = _pointPurple,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: textSub,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 36,
          child: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textMain,
            ),
            decoration:
                AppDecoration.customInputDecoration(
                  context,
                  hintText: "0.0",
                  borderRadius: 7,
                  bgColor: inputBg,
                ).copyWith(
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      AppHelper.translate("points_short"),
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w500,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 0,
                    minHeight: 0,
                  ),
                ),
          ),
        ),
      ],
    );
  }
}
