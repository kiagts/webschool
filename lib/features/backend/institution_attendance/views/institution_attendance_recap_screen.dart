import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../student_point/views/student_point_recap_screen.dart';
import '../controllers/institution_attendance_recap_controller.dart';

class InstitutionAttendanceRecapScreen extends StatefulWidget {
  final DateTime? initialDate;
  final String? initialClassId;

  const InstitutionAttendanceRecapScreen({
    super.key,
    this.initialDate,
    this.initialClassId,
  });

  @override
  State<InstitutionAttendanceRecapScreen> createState() => _InstitutionAttendanceRecapScreenState();
}

class _InstitutionAttendanceRecapScreenState extends State<InstitutionAttendanceRecapScreen> {
  late InstitutionAttendanceRecapController controller;

  /// Smart View Toggle: `true` = Tampilkan slot mapel di bawah baris, `false` = Mode Ringkas (1 baris per siswa)
  final RxBool _showInlineSlots = true.obs;

  // --- REFINED MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.50);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      InstitutionAttendanceRecapController(
        context: context,
        initialDate: widget.initialDate,
        initialClassId: widget.initialClassId,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceRecapController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now.add(const Duration(days: 7)),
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
      controller.changeDate(picked);
    }
  }

  void _showEditStatusBottomSheet(
    String studentId,
    AttendanceStudentDetail detail,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => _EditStatusBottomSheet(
        studentId: studentId,
        detail: detail,
        controller: controller,
      ),
    );
  }

  void _showSyncOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('sync_options'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('select_sync_method'),
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 18),
              _buildSyncOptionTile(
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('soft_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('soft_sync'),
                subtitle: AppHelper.translate('soft_sync_desc'),
                icon: Remix.refresh_line,
                color: _primarySoft,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: false,
                  );
                },
              ),
              const SizedBox(height: 10),
              _buildSyncOptionTile(
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('hard_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('hard_sync'),
                subtitle: AppHelper.translate('hard_sync_desc'),
                icon: Remix.refresh_fill,
                color: _colorAbsent,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: true,
                  );
                },
              ),
              if (!controller.isAllClassesMode.value && controller.availableClasses.length > 1) ...[
                const SizedBox(height: 10),
                _buildSyncOptionTile(
                  title: AppHelper.translate('recap_and_finalize_all_classes_btn'),
                  subtitle: AppHelper.translate(
                    'recap_and_finalize_all_classes_desc',
                  ),
                  icon: Remix.stack_line,
                  color: _colorPresent,
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.compileAndSaveAllClassesRecap(
                      isFinal: true,
                      isHardSync: false,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: _textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. CATCHY RECAP ANALYTICS GRAPH (RADIAL RING + PER-SLOT BAR CHART)
  // ===========================================================================
  Widget _buildRecapVisualAnalyticsCard(InstitutionAttendanceRecapModel? recap) {
    final int total = recap?.totalStudents ?? 0;
    final int present = recap?.presentCount ?? 0;
    final int lateCount = recap?.lateCount ?? 0;
    final int earlyCount = recap?.earlyCount ?? 0;
    final int permit = recap?.permitCount ?? 0;
    final int sick = recap?.sickCount ?? 0;
    final int absent = recap?.absentCount ?? 0;

    final int effectivePresent = present + lateCount + earlyCount;
    final int rate = total > 0 ? ((effectivePresent / total) * 100).clamp(0, 100).round() : 0;

    final List<({String label, double presentRatio, double permRatio})> slotBars = [];
    if (recap != null && recap.slotMetadata.isNotEmpty) {
      final sortedSlotNums = recap.slotMetadata.keys.map((k) => int.tryParse(k) ?? 0).where((n) => n > 0).toList()..sort();

      for (final sNum in sortedSlotNums) {
        final key = sNum.toString();
        int sPresent = 0;
        int sPermSick = 0;
        for (final st in recap.attendanceData.values) {
          final sd = st.slots[key];
          if (sd != null) {
            if (sd.status == 'present') {
              sPresent++;
            } else if (sd.status == 'permission' || sd.status == 'sick') {
              sPermSick++;
            }
          }
        }
        final double pRatio = total > 0 ? (sPresent / total) : 0.0;
        final double iRatio = total > 0 ? (sPermSick / total) : 0.0;
        slotBars.add((
          label: 'J$sNum',
          presentRatio: pRatio.clamp(0.0, 1.0),
          permRatio: iRatio.clamp(0.0, 1.0),
        ));
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(72, 72),
                      painter: _RecapDonutChartPainter(
                        presentCount: present,
                        lateEarlyCount: lateCount + earlyCount,
                        permSickCount: permit + sick,
                        absentCount: absent,
                        presentColor: _colorPresent,
                        lateColor: _colorLate,
                        permColor: _colorPerm,
                        absentColor: _colorAbsent,
                        isDark: _isDark,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "$rate%",
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          "Hadir",
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              Expanded(
                child: slotBars.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Kehadiran Per Jam Pelajaran",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _textSecondary,
                                ),
                              ),
                              Text(
                                "$total Siswa",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _primarySoft,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 54,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _RecapSlotBarChartPainter(
                                bars: slotBars,
                                presentColor: _colorPresent,
                                permColor: _colorPerm,
                                textColor: _textSecondary,
                                isDark: _isDark,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _buildMiniLegendMetric("Hadir", present, _colorPresent),
                          _buildMiniLegendMetric("Telat/Cepat", lateCount + earlyCount, _colorLate),
                          _buildMiniLegendMetric("Izin/Sakit", permit + sick, _colorPerm),
                          _buildMiniLegendMetric("Alpa", absent, _colorAbsent),
                        ],
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Obx(() {
              final r = controller.currentRecap.value;
              final lateAndEarlyCount = r?.attendanceData.values.where((d) => d.finalStatus == 'late_and_early').length ?? 0;

              final filterItems = [
                ('present', 'Hadir', r?.presentCount ?? 0, _colorPresent),
                ('late', 'Telat', r?.lateCount ?? 0, _colorLate),
                ('early', 'Pulang Cepat', r?.earlyCount ?? 0, Colors.blue),
                ('late_and_early', 'Telat & Cepat', lateAndEarlyCount, Colors.deepOrange),
                ('permission', 'Izin', r?.permitCount ?? 0, _colorPerm),
                ('sick', 'Sakit', r?.sickCount ?? 0, _colorSick),
                ('absent', 'Alpa', r?.absentCount ?? 0, _colorAbsent),
              ];

              return Row(
                children: filterItems.map((item) {
                  final bool isSelected = controller.activeFilters.contains(item.$1);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => controller.toggleFilter(item.$1),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? _textPrimary : _cardBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? _textPrimary : _borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: item.$4,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              "${item.$2} (${item.$3})",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? _cardBg : _textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniLegendMetric(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          "$label: $count",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
      ],
    );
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
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Obx(() {
          final isFinalized = controller.currentRecap.value?.isFinalized ?? false;
          final hasData = controller.currentRecap.value != null;
          final clsName = controller.isAllClassesMode.value ? AppHelper.translate('all_classes') : controller.selectedClass.value?.name;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  clsName != null ? "${AppHelper.translate('daily_recap')} • $clsName" : AppHelper.translate('daily_attendance_recap_title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
              if (hasData) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isFinalized ? _colorPresent : _colorLate,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFinalized ? "Final" : "Draft",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
        actions: [
          Obx(() {
            final hasData = controller.currentRecap.value != null;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            if (controller.isLoading.value) return const SizedBox.shrink();

            return Row(
              children: [
                if (hasData)
                  IconButton(
                    icon: Icon(Remix.delete_bin_6_line, color: _textSecondary, size: 17),
                    tooltip: AppHelper.translate('delete_recap'),
                    onPressed: _showDeleteConfirmationDialog,
                  ),
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        builder: (_) => Row(
                          children: [
                            const Icon(Remix.save_3_line, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!hasUnsavedChanges) const SizedBox(width: 12),
              ],
            );
          }),
        ],
      ),
      floatingActionButton: Obx(() {
        if (controller.isLoading.value || !isMobile || !controller.hasClassOrAllSelected) {
          return const SizedBox.shrink();
        }
        final isFinalized = controller.currentRecap.value?.isFinalized == true;
        final isCurrentSessionHoliday = controller.isHolidayState.value;

        if (isFinalized || isCurrentSessionHoliday) {
          return const SizedBox.shrink();
        }

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: _primarySoft,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          icon: const Icon(Remix.refresh_line, color: Colors.white, size: 17),
          label: Text(
            AppHelper.translate('sync'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        );
      }),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: MINIMALIST HEADER, CLASS CHIPS & ANALYTICS GRAPH ---
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 16 : 24,
                          18,
                          isMobile ? 16 : 24,
                          14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Bar: Date Picker + Finalize/Sync Actions
                            Row(
                              children: [
                                InkWell(
                                  onTap: () => _pickDate(context),
                                  borderRadius: BorderRadius.circular(9),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _scaffoldBg,
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Remix.calendar_line, size: 14, color: _primarySoft),
                                        const SizedBox(width: 6),
                                        Text(
                                          DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Obx(() {
                                  final isFinalized = controller.currentRecap.value?.isFinalized == true;
                                  final hasData = controller.currentRecap.value != null;
                                  final classSelected = controller.hasClassOrAllSelected;
                                  final isCurrentSessionHoliday = controller.isHolidayState.value;

                                  if (!classSelected || isCurrentSessionHoliday) {
                                    return const SizedBox.shrink();
                                  }

                                  return Row(
                                    children: [
                                      if (isFinalized)
                                        DynamicButton(
                                          onTap: () => controller.unfinalizeRecap(),
                                          backgroundColor: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(Remix.lock_unlock_line, size: 13, color: _textSecondary),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('unfinalize'),
                                                style: TextStyle(
                                                  color: _textSecondary,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (!isFinalized && hasData) ...[
                                        DynamicButton(
                                          onTap: () => controller.finalizeRecap(),
                                          backgroundColor: _colorPresent,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                          builder: (_) => Row(
                                            children: [
                                              const Icon(Remix.lock_2_line, size: 13, color: Colors.white),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('finalize'),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      if (!isFinalized && !isMobile)
                                        DynamicButton(
                                          onTap: _showSyncOptionsBottomSheet,
                                          backgroundColor: _primarySoft,
                                          borderRadius: BorderRadius.circular(9),
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(
                                                hasData ? Remix.refresh_line : Remix.download_cloud_2_line,
                                                size: 13,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                hasData ? AppHelper.translate('sync') : AppHelper.translate('pull_data'),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Classroom Selector Strip (Semua Kelas + Per Kelas)
                            if (controller.availableClasses.isNotEmpty) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6.0),
                                      child: InkWell(
                                        onTap: () => controller.changeClass(null),
                                        borderRadius: BorderRadius.circular(8),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 150),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
                                          decoration: BoxDecoration(
                                            color: controller.isAllClassesMode.value ? _primarySoft : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: controller.isAllClassesMode.value ? _primarySoft : _borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Remix.stack_line,
                                                size: 12.5,
                                                color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                "${AppHelper.translate('all_classes')} (${controller.availableClasses.length})",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: controller.isAllClassesMode.value ? FontWeight.w600 : FontWeight.w500,
                                                  color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    ...controller.availableClasses.map((cls) {
                                      final isSelected = !controller.isAllClassesMode.value && controller.selectedClass.value?.id == cls.id;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 6.0),
                                        child: InkWell(
                                          onTap: () => controller.changeClass(cls),
                                          borderRadius: BorderRadius.circular(8),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 150),
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
                                            decoration: BoxDecoration(
                                              color: isSelected ? _textPrimary : _scaffoldBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected ? _textPrimary : _borderColor,
                                              ),
                                            ),
                                            child: Text(
                                              cls.name ?? AppHelper.translate('unknown'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                color: isSelected ? _cardBg : _textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Catchy Visual Analytics & Filter Card
                            Obx(() {
                              final isCurrentSessionHoliday = controller.isHolidayState.value;

                              if (controller.hasClassOrAllSelected && !isCurrentSessionHoliday) {
                                return _buildRecapVisualAnalyticsCard(
                                  controller.currentRecap.value,
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY SEARCH & SMART VIEW HEADER ---
                    Obx(() {
                      final isCurrentSessionHoliday = controller.isHolidayState.value;

                      if (controller.hasClassOrAllSelected && !isCurrentSessionHoliday) {
                        return SliverPersistentHeader(
                          pinned: true,
                          delegate: _StickyFilterDelegate(
                            height: 92,
                            child: Container(
                              color: _cardBg,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          "${AppHelper.translate('student_list_label')} (${controller.filteredStudentDetails.length})",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (controller.canAccessStudentPointRecap) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () {
                                            AppRoutes.pushGlobalScreen(
                                              child: StudentPointRecapScreen(
                                                initialClassId: controller.selectedClass.value?.id,
                                                initialDate: controller.selectedDate.value,
                                              ),
                                            );
                                          },
                                          borderRadius: BorderRadius.circular(9),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isMobile ? 8 : 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                0xFF8B5CF6,
                                              ).withOpacity(0.10),
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(
                                                color: const Color(
                                                  0xFF8B5CF6,
                                                ).withOpacity(0.35),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Remix.medal_2_line,
                                                  size: 13.5,
                                                  color: Color(0xFF8B5CF6),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isMobile
                                                      ? AppHelper.translate(
                                                          'points_short',
                                                        )
                                                      : AppHelper.translate(
                                                          'point_recap_btn',
                                                        ),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 11,
                                                    color: Color(0xFF8B5CF6),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 6),
                                      Obx(() {
                                        final showSlots = _showInlineSlots.value;
                                        return InkWell(
                                          onTap: () => _showInlineSlots.value = !showSlots,
                                          borderRadius: BorderRadius.circular(7),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(color: _borderColor),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  showSlots ? Remix.layout_grid_line : Remix.list_check_2,
                                                  size: 12,
                                                  color: _textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  showSlots ? "Detail Jam" : "Ringkas",
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                      Obx(() {
                                        if (controller.activeFilters.isNotEmpty) {
                                          return Padding(
                                            padding: const EdgeInsets.only(left: 6),
                                            child: InkWell(
                                              onTap: () => controller.toggleFilter('all'),
                                              child: Text(
                                                "Reset",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: _colorAbsent,
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                        return const SizedBox.shrink();
                                      }),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 36,
                                    child: TextField(
                                      onChanged: (val) => controller.searchQuery.value = val,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate('search_student_name'),
                                        hintStyle: TextStyle(fontSize: 11.5, color: _textSecondary),
                                        prefixIcon: Icon(Remix.search_line, size: 15, color: _textSecondary),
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
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }),

                    // --- SECTION 3: MINIMALIST STUDENT LIST ---
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                      sliver: Obx(() {
                        if (controller.isFetchingData.value || controller.isProcessingRecap.value) {
                          return const SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: LoadingAnimationWidget(),
                              ),
                            ),
                          );
                        }

                        final isCurrentSessionHoliday = controller.isHolidayState.value;

                        if (isCurrentSessionHoliday) {
                          return SliverToBoxAdapter(
                            child: Container(
                              margin: const EdgeInsets.only(top: 16),
                              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Column(
                                children: [
                                  Icon(Remix.calendar_check_line, size: 40, color: _colorPresent),
                                  const SizedBox(height: 12),
                                  Text(
                                    AppHelper.translate('today_is_free'),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate('no_daily_attendance_for_holiday'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12, color: _textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (!controller.hasClassOrAllSelected) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(50.0),
                                child: Column(
                                  children: [
                                    Icon(Remix.stack_line, size: 36, color: _textSecondary.withOpacity(0.3)),
                                    const SizedBox(height: 12),
                                    Text(
                                      AppHelper.translate('select_class_filter'),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        if (controller.filteredStudentDetails.isEmpty) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(40.0),
                                child: Column(
                                  children: [
                                    Icon(Remix.inbox_archive_line, size: 36, color: _textSecondary.withOpacity(0.3)),
                                    const SizedBox(height: 10),
                                    Text(
                                      controller.currentRecap.value == null ? AppHelper.translate('pull_data') : AppHelper.translate('data_not_found'),
                                      style: TextStyle(color: _textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        return SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final entry = controller.filteredStudentDetails[index];
                              return _buildMinimalistStudentRow(entry.key, entry.value);
                            },
                            childCount: controller.filteredStudentDetails.length,
                          ),
                        );
                      }),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 90)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. MINIMALIST STUDENT ROW (CLEAN NEUTRAL AVATAR, COMPACT SLOTS)
  // ===========================================================================
  Widget _buildMinimalistStudentRow(
    String studentId,
    AttendanceStudentDetail detail,
  ) {
    Color statusColor = _colorAbsent;
    if (detail.finalStatus == 'present') {
      statusColor = _colorPresent;
    } else if (detail.finalStatus == 'late') {
      statusColor = _colorLate;
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
    } else if (detail.finalStatus == 'permission') {
      statusColor = _colorPerm;
    } else if (detail.finalStatus == 'sick') {
      statusColor = _colorSick;
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = Colors.deepOrange;
    }

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;
    final sortedSlots = detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    final String statusLabel = detail.finalStatus == 'late_and_early' ? AppHelper.translate('late_and_early') : AppHelper.translate(detail.finalStatus);

    return Obx(() {
      final bool showSlots = _showInlineSlots.value;

      return InkWell(
        onTap: isFinalized ? null : () => _showEditStatusBottomSheet(studentId, detail),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                alignment: Alignment.center,
                child: Text(
                  detail.name.isNotEmpty ? detail.name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: _textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: _textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              if (detail.isManualOverride) ...[
                                const SizedBox(width: 4),
                                Icon(Remix.edit_2_fill, size: 8.5, color: _textSecondary),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),

                    Row(
                      children: [
                        if (controller.isAllClassesMode.value && detail.className.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5.5,
                              vertical: 1.5,
                            ),
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              detail.className,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          "$inTime → $outTime",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        if (detail.notes != null && detail.notes!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "• ${detail.notes}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _primarySoft,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    Builder(
                      builder: (_) {
                        final double earnedPts = controller.studentDailyPointsMap[studentId] ?? 0.0;
                        final StudentPointDirection ptDir = controller.studentDailyPointDirectionsMap[studentId] ?? (detail.finalStatus == 'present' ? StudentPointDirection.positive : StudentPointDirection.negative);
                        final bool isNegativePt = ptDir == StudentPointDirection.negative;
                        final Color ptColor = isNegativePt ? _colorAbsent : _colorPresent;
                        final String ptPrefix = isNegativePt ? '-' : '+';
                        final IconData ptIcon = isNegativePt ? Remix.indeterminate_circle_line : Remix.medal_2_line;
                        final String ptReason = controller.studentDailyPointReasonsMap[studentId] ?? '';
                        if (earnedPts <= 0 && ptReason.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (earnedPts > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ptColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: ptColor.withOpacity(0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        ptIcon,
                                        size: 11,
                                        color: ptColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "$ptPrefix${earnedPts.toStringAsFixed(1)} ${AppHelper.translate('points_short')}",
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: ptColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (ptReason.isNotEmpty)
                                Text(
                                  ptReason,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: isNegativePt ? _colorAbsent.withOpacity(0.85) : _textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),

                    if (showSlots && sortedSlots.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: sortedSlots.map((slotDetail) {
                          Color dotColor = _textSecondary.withOpacity(0.3);
                          IconData dialogIcon = Remix.subtract_line;
                          bool isSet = true;

                          if (slotDetail.status == 'present') {
                            dotColor = _colorPresent;
                            dialogIcon = Remix.check_line;
                          } else if (slotDetail.status == 'absent') {
                            dotColor = _colorAbsent;
                            dialogIcon = Remix.close_line;
                          } else if (slotDetail.status == 'permission') {
                            dotColor = _colorPerm;
                            dialogIcon = Remix.mail_check_line;
                          } else if (slotDetail.status == 'sick') {
                            dotColor = _colorSick;
                            dialogIcon = Remix.heart_pulse_line;
                          } else {
                            isSet = false;
                          }

                          final meta = controller.currentRecap.value?.slotMetadata[slotDetail.slotNumber.toString()];
                          final subjName = meta?.subjectName ?? '-';

                          return GestureDetector(
                            onTap: () => _showSlotDetailDialog(
                              detail.name,
                              slotDetail,
                              meta,
                              dotColor,
                              dialogIcon,
                            ),
                            child: Opacity(
                              opacity: isSet ? 1.0 : 0.45,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: _scaffoldBg,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: dotColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "J${slotDetail.slotNumber} • $subjName",
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w500,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  void _showSlotDetailDialog(
    String studentName,
    SlotAttendanceDetail slotDetail,
    ClassSlotMetadata? meta,
    Color color,
    IconData icon,
  ) {
    String statusText = AppHelper.translate('not_yet_attended');
    if (slotDetail.status == 'present') {
      statusText = AppHelper.translate('present');
    } else if (slotDetail.status == 'absent') {
      statusText = AppHelper.translate('absent_without_reason');
    } else if (slotDetail.status == 'permission') {
      statusText = AppHelper.translate('permission');
    } else if (slotDetail.status == 'sick') {
      statusText = AppHelper.translate('sick');
    }

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 420, minWidth: 280),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.all(22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusText,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: _textPrimary,
                        ),
                      ),
                      Text(
                        "Jam ${slotDetail.slotNumber} • ${meta?.timeRange ?? '-'}",
                        style: TextStyle(color: _textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _buildDetailRow(
              Remix.book_open_line,
              AppHelper.translate('subject'),
              meta?.subjectName ?? '-',
            ),
            const SizedBox(height: 10),
            _buildDetailRow(
              Remix.user_location_line,
              AppHelper.translate('teacher_in_charge'),
              meta?.teacherName ?? '-',
            ),
            if (slotDetail.isManualOverride) ...[
              const SizedBox(height: 10),
              _buildDetailRow(
                Remix.user_settings_line,
                AppHelper.translate("edited_by_label"),
                slotDetail.editedByName ?? 'Admin',
              ),
            ],
            if (slotDetail.notes != null && slotDetail.notes!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  slotDetail.notes!,
                  style: TextStyle(fontSize: 12, color: _textPrimary),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: DynamicButton(
                onTap: () => Navigator.pop(ctx),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
                padding: const EdgeInsets.symmetric(vertical: 10),
                builder: (_) => Text(
                  AppHelper.translate('close'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 10, color: _textSecondary)),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 440),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate('delete_recap_question'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
        ),
        content: Text(
          AppHelper.translate('delete_recap_desc'),
          style: TextStyle(fontSize: 13, color: _textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteRecap();
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete_recap'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER 1: RECAP DONUT CHART
// =============================================================================
class _RecapDonutChartPainter extends CustomPainter {
  final int presentCount;
  final int lateEarlyCount;
  final int permSickCount;
  final int absentCount;
  final Color presentColor;
  final Color lateColor;
  final Color permColor;
  final Color absentColor;
  final bool isDark;

  _RecapDonutChartPainter({
    required this.presentCount,
    required this.lateEarlyCount,
    required this.permSickCount,
    required this.absentCount,
    required this.presentColor,
    required this.lateColor,
    required this.permColor,
    required this.absentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = presentCount + lateEarlyCount + permSickCount + absentCount;
    final Paint bgPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);
    if (total <= 0) return;

    final segments = [
      (presentCount, presentColor),
      (lateEarlyCount, lateColor),
      (permSickCount, permColor),
      (absentCount, absentColor),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final double sweep = (seg.$1 / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = seg.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RecapDonutChartPainter oldDelegate) => true;
}

// =============================================================================
// CUSTOM PAINTER 2: PER-SLOT ATTENDANCE BAR CHART
// =============================================================================
class _RecapSlotBarChartPainter extends CustomPainter {
  final List<({String label, double presentRatio, double permRatio})> bars;
  final Color presentColor;
  final Color permColor;
  final Color textColor;
  final bool isDark;

  _RecapSlotBarChartPainter({
    required this.bars,
    required this.presentColor,
    required this.permColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    const double labelH = 14.0;
    final double maxBarH = size.height - labelH - 4;
    final int n = bars.length;
    final double slotW = size.width / n;
    final double barW = math.min(14.0, slotW * 0.48);

    for (int i = 0; i < n; i++) {
      final b = bars[i];
      final double cx = (i + 0.5) * slotW;
      final Rect trackRect = Rect.fromLTWH(
        cx - barW / 2,
        0,
        barW,
        maxBarH,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(trackRect, const Radius.circular(4)),
        Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06),
      );

      final double totalRatio = (b.presentRatio + b.permRatio).clamp(0.0, 1.0);
      if (totalRatio > 0) {
        final double totalH = maxBarH * totalRatio;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, maxBarH - totalH, barW, totalH),
            const Radius.circular(4),
          ),
          Paint()..color = permColor.withOpacity(0.75),
        );
      }

      if (b.presentRatio > 0) {
        final double pH = maxBarH * b.presentRatio;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, maxBarH - pH, barW, pH),
            const Radius.circular(4),
          ),
          Paint()..color = presentColor,
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(cx - tp.width / 2, maxBarH + 3));
    }
  }

  @override
  bool shouldRepaint(covariant _RecapSlotBarChartPainter oldDelegate) => true;
}

// =============================================================================
// BOTTOM SHEET EDIT STATUS RECAP (MINIMALIST)
// =============================================================================
class _EditStatusBottomSheet extends StatefulWidget {
  final String studentId;
  final AttendanceStudentDetail detail;
  final InstitutionAttendanceRecapController controller;

  const _EditStatusBottomSheet({
    required this.studentId,
    required this.detail,
    required this.controller,
  });

  @override
  State<_EditStatusBottomSheet> createState() => _EditStatusBottomSheetState();
}

class _EditStatusBottomSheetState extends State<_EditStatusBottomSheet> {
  int currentTab = 0;
  bool isFetchingRaw = false;

  late String localGlobalStatus;
  late TextEditingController globalNoteController;
  late bool localIsGlobalOverride;

  List<SlotAttendanceDetail> sortedSlots = [];
  Map<int, String> slotStatusUpdates = {};
  Map<int, TextEditingController> slotNoteControllers = {};
  Map<int, bool> localSlotOverrides = {};

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

  @override
  void initState() {
    super.initState();
    localGlobalStatus = widget.detail.finalStatus;
    localIsGlobalOverride = widget.detail.isManualOverride;
    globalNoteController = TextEditingController(text: widget.detail.notes ?? '');

    sortedSlots = widget.detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    for (var slot in sortedSlots) {
      slotStatusUpdates[slot.slotNumber] = slot.status;
      localSlotOverrides[slot.slotNumber] = slot.isManualOverride;
      slotNoteControllers[slot.slotNumber] = TextEditingController(text: slot.notes ?? '');
    }
  }

  @override
  void dispose() {
    globalNoteController.dispose();
    for (var ctrl in slotNoteControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _handleResetGlobal() async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId, isGlobal: true);
    if (!mounted) return;
    setState(() {
      localGlobalStatus = rawData['status'];
      globalNoteController.text = rawData['note'] ?? '';
      localIsGlobalOverride = false;
      isFetchingRaw = false;
    });
  }

  Future<void> _handleResetSlot(int slotNumber) async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId, slotNumber: slotNumber);
    if (!mounted) return;
    setState(() {
      slotStatusUpdates[slotNumber] = rawData['status'];
      slotNoteControllers[slotNumber]!.text = rawData['note'] ?? '';
      localSlotOverrides[slotNumber] = false;
      isFetchingRaw = false;
    });
  }

  void _onApply() {
    final Map<int, String> changedSlotStatus = {};
    final Map<int, String> changedSlotNotes = {};
    final Map<int, bool> changedSlotOverrides = {};

    for (var slot in sortedSlots) {
      final currentStatus = slotStatusUpdates[slot.slotNumber];
      final currentNote = slotNoteControllers[slot.slotNumber]!.text.trim();
      final originalNote = slot.notes ?? '';

      bool slotChanged = false;
      if (currentStatus != slot.status) {
        changedSlotStatus[slot.slotNumber] = currentStatus!;
        slotChanged = true;
      }
      if (currentNote != originalNote) {
        changedSlotNotes[slot.slotNumber] = currentNote;
        slotChanged = true;
      }
      if (slotChanged || localSlotOverrides[slot.slotNumber] != slot.isManualOverride) {
        changedSlotOverrides[slot.slotNumber] = localSlotOverrides[slot.slotNumber]!;
      }
    }

    final bool isGlobalChanged = (localGlobalStatus != widget.detail.finalStatus) || (globalNoteController.text.trim() != (widget.detail.notes ?? '')) || (localIsGlobalOverride != widget.detail.isManualOverride);

    widget.controller.updateStudentStatus(
      widget.studentId,
      localGlobalStatus,
      globalNoteController.text,
      isGlobalChanged: isGlobalChanged,
      isGlobalManualOverride: localIsGlobalOverride,
      slotStatusUpdates: changedSlotStatus.isEmpty ? null : changedSlotStatus,
      slotNoteUpdates: changedSlotNotes.isEmpty ? null : changedSlotNotes,
      slotManualOverrides: changedSlotOverrides.isEmpty ? null : changedSlotOverrides,
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.cardColor;
    final scaffoldBg = theme.brightness == Brightness.dark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final borderColor = theme.dividerColor.withOpacity(0.08);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.5);

    final statusOptions = [
      {'label': 'Hadir', 'value': 'present', 'color': _colorPresent},
      {'label': 'Telat', 'value': 'late', 'color': _colorLate},
      {'label': 'Pulang Cepat', 'value': 'early', 'color': Colors.blue},
      {'label': 'Telat & Cepat', 'value': 'late_and_early', 'color': Colors.deepOrange},
      {'label': 'Izin', 'value': 'permission', 'color': _colorPerm},
      {'label': 'Sakit', 'value': 'sick', 'color': _colorSick},
      {'label': 'Alpa', 'value': 'absent', 'color': _colorAbsent},
    ];

    final double maxSheetHeight = MediaQuery.of(context).size.height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Stack(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "Kelas ${widget.detail.className} • Ubah Status & Catatan",
                            style: TextStyle(fontSize: 11, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          size: 17,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTabPill(
                          "Status Harian",
                          currentTab == 0,
                          () => setState(() => currentTab = 0),
                          cardBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
                      Expanded(
                        child: _buildTabPill(
                          "Status & Catatan Per Jam (${sortedSlots.length})",
                          currentTab == 1,
                          () => setState(() => currentTab = 1),
                          cardBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (currentTab == 0) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: statusOptions.map<Widget>((item) {
                              final isSelected = localGlobalStatus == item['value'];
                              final activeColor = item['color'] as Color;
                              return GestureDetector(
                                onTap: () => setState(() {
                                  localGlobalStatus = item['value'] as String;
                                  localIsGlobalOverride = true;
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? activeColor.withOpacity(0.10) : scaffoldBg,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: activeColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        item['label'] as String,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                          color: isSelected ? activeColor : textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: globalNoteController,
                            maxLines: 2,
                            onChanged: (_) => setState(() => localIsGlobalOverride = true),
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                            decoration: InputDecoration(
                              hintText: AppHelper.translate('enter_reason_for_leave'),
                              hintStyle: TextStyle(fontSize: 11.5, color: textSecondary.withOpacity(0.6)),
                              filled: true,
                              fillColor: scaffoldBg,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: borderColor),
                              ),
                            ),
                          ),
                          if (localIsGlobalOverride) ...[
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: _handleResetGlobal,
                              child: Text(
                                "Reset ke status mesin/perizinan asli",
                                style: TextStyle(
                                  color: _colorAbsent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ] else ...[
                          sortedSlots.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                    child: Text(
                                      AppHelper.translate("no_subject_slot_today"),
                                      style: TextStyle(color: textSecondary, fontSize: 12),
                                    ),
                                  ),
                                )
                              : Column(
                                  children: sortedSlots.map<Widget>((slot) {
                                    final meta = widget.controller.currentRecap.value?.slotMetadata[slot.slotNumber.toString()];
                                    final subjName = meta?.subjectName ?? '-';
                                    final currentSlotStatus = slotStatusUpdates[slot.slotNumber];
                                    final isSlotOverridden = localSlotOverrides[slot.slotNumber] ?? false;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: scaffoldBg,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                "Jam ${slot.slotNumber} • $subjName",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: textPrimary,
                                                ),
                                              ),
                                              const Spacer(),
                                              if (isSlotOverridden)
                                                InkWell(
                                                  onTap: () => _handleResetSlot(slot.slotNumber),
                                                  child: Text(
                                                    "Reset",
                                                    style: TextStyle(
                                                      color: _colorAbsent,
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children:
                                                [
                                                  {'label': 'Hadir', 'value': 'present', 'color': _colorPresent},
                                                  {'label': 'Izin', 'value': 'permission', 'color': _colorPerm},
                                                  {'label': 'Sakit', 'value': 'sick', 'color': _colorSick},
                                                  {'label': 'Alpa', 'value': 'absent', 'color': _colorAbsent},
                                                  {'label': 'Kosong', 'value': 'none', 'color': Colors.grey},
                                                ].map<Widget>((item) {
                                                  final isSelected = currentSlotStatus == item['value'];
                                                  final activeColor = item['color'] as Color;
                                                  return GestureDetector(
                                                    onTap: () => setState(() {
                                                      slotStatusUpdates[slot.slotNumber] = item['value'] as String;
                                                      localSlotOverrides[slot.slotNumber] = true;
                                                    }),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                                      decoration: BoxDecoration(
                                                        color: isSelected ? activeColor.withOpacity(0.12) : cardBg,
                                                        borderRadius: BorderRadius.circular(7),
                                                        border: Border.all(
                                                          color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        item['label'] as String,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                          color: isSelected ? activeColor : textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                          ),
                                          const SizedBox(height: 9),
                                          SizedBox(
                                            height: 36,
                                            child: TextField(
                                              controller: slotNoteControllers[slot.slotNumber],
                                              onChanged: (_) => setState(() {
                                                localSlotOverrides[slot.slotNumber] = true;
                                              }),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w500,
                                                color: textPrimary,
                                              ),
                                              decoration: InputDecoration(
                                                hintText: "Catatan Jam ${slot.slotNumber} (opsional)...",
                                                hintStyle: TextStyle(
                                                  fontSize: 11,
                                                  color: textSecondary.withOpacity(0.65),
                                                ),
                                                prefixIcon: Icon(
                                                  Remix.sticky_note_line,
                                                  size: 14,
                                                  color: textSecondary,
                                                ),
                                                filled: true,
                                                fillColor: cardBg,
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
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
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: scaffoldBg,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: borderColor),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            AppHelper.translate('cancel'),
                            style: TextStyle(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: DynamicButton(
                        onTap: isFetchingRaw ? null : _onApply,
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(11),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        builder: (_) => Text(
                          AppHelper.translate('apply'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isFetchingRaw)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: const Center(child: LoadingAnimationWidget()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabPill(
    String label,
    bool active,
    VoidCallback onTap,
    Color cardBg,
    Color textPrimary,
    Color textSecondary,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? textPrimary : textSecondary,
          ),
        ),
      ),
    );
  }
}

class _StickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterDelegate({required this.child, required this.height});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyFilterDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
