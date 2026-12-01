import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/institution_attendance/views/custom_attendance_recap_screen.dart';
import 'package:skulhub/features/backend/institution_attendance/views/institution_attendance_recap_screen.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/attendance_records_controller.dart';
import 'barcode_attendance_screen.dart';
import 'dynamic_qr_attendance_screen.dart';

class AttendanceRecordsScreen extends StatefulWidget {
  final bool isEventMode;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialSessionId;
  final DateTime? initialDate;

  const AttendanceRecordsScreen({
    super.key,
    this.isEventMode = false,
    this.initialSession,
    this.initialSessionId,
    this.initialDate,
  });

  @override
  State<AttendanceRecordsScreen> createState() => _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState extends State<AttendanceRecordsScreen> {
  late AttendanceRecordsController controller;
  final userController = Get.find<UserController>();
  final TextEditingController _searchController = TextEditingController();

  // --- MODERN MINIMALIST PALETTE ---
  final Color _primarySoft = const Color(0xFF4F46E5); // Indigo
  final Color _colorPresent = const Color(0xFF10B981); // Emerald
  final Color _colorAbsent = const Color(0xFFF43F5E); // Rose
  final Color _colorPerm = const Color(0xFF3B82F6); // Blue
  final Color _colorSick = const Color(0xFFF59E0B); // Amber
  final Color _colorLate = const Color(0xFFF97316); // Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0).withOpacity(0.9);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<AttendanceRecordsController>()) {
      Get.delete<AttendanceRecordsController>();
    }
    controller = Get.put(
      AttendanceRecordsController(
        context: context,
        isEventMode: widget.isEventMode,
        initialSession: widget.initialSession,
        initialSessionId: widget.initialSessionId,
        initialDate: widget.initialDate,
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (Get.isRegistered<AttendanceRecordsController>()) {
      Get.delete<AttendanceRecordsController>();
    }
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: _isDark ? ColorScheme.dark(primary: _primarySoft) : ColorScheme.light(primary: _primarySoft),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  // ===========================================================================
  // DIALOG & BOTTOM SHEET HAPUS RECORDS (SEBAGIAN / SELURUH SISWA - ADMIN)
  // ===========================================================================

  void _showDeleteManagementBottomSheet() {
    if (!controller.canDeleteRecords) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Obx(() {
              final totalRec = controller.totalRecordedCount;
              final filteredRec = controller.filteredRecordedCount;
              final hasActiveFilter = controller.activeFilters.isNotEmpty || controller.selectedClassFilter.value != controller.allClassesLabel || controller.searchQuery.value.trim().isNotEmpty;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: _borderColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('manage_delete_records'),
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.translate(
                                'manage_delete_records_desc',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Icon(
                            Remix.close_line,
                            size: 16,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Opsi 1: Pilih Sebagian Siswa (Multi-Select Mode)
                  _buildBottomSheetOption(
                    icon: Remix.check_double_line,
                    color: _primarySoft,
                    title: AppHelper.translate('select_specific_students_delete'),
                    subtitle: AppHelper.translate(
                      'select_specific_students_delete_desc',
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      controller.toggleSelectionMode(force: true);
                    },
                  ),

                  // Opsi 2: Hapus Semua pada Filter / Kelas Aktif (jika sedang memfilter)
                  if (hasActiveFilter && filteredRec > 0 && filteredRec < totalRec) ...[
                    const SizedBox(height: 10),
                    _buildBottomSheetOption(
                      icon: Remix.delete_bin_line,
                      color: _colorLate,
                      title: AppHelper.translate(
                        'delete_filtered_records_count',
                        args: [filteredRec.toString()],
                      ),
                      subtitle: AppHelper.translate(
                        'delete_filtered_records_desc',
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _confirmDeleteAllDialog(onlyFiltered: true);
                      },
                    ),
                  ],

                  // Opsi 3: Hapus Seluruh Records pada Sesi & Tanggal Ini
                  const SizedBox(height: 10),
                  _buildBottomSheetOption(
                    icon: Remix.delete_bin_6_line,
                    color: _colorAbsent,
                    title: AppHelper.translate(
                      'delete_all_session_records_count',
                      args: [totalRec.toString()],
                    ),
                    subtitle: AppHelper.translate(
                      'delete_all_session_records_desc',
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _confirmDeleteAllDialog(onlyFiltered: false);
                    },
                  ),
                ],
              );
            }),
          ),
        );
      },
    );
  }

  void _confirmDeleteSingleDialog(String studentId, String studentName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 420),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(Remix.error_warning_line, color: _colorAbsent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppHelper.translate('delete_attendance'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: _textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          AppHelper.translate(
            'confirm_delete_single_student_record',
            args: [studentName],
          ),
          style: TextStyle(fontSize: 12.5, color: _textSecondary, height: 1.4),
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
              controller.deleteSingleStudentRecord(studentId, studentName);
            },
            backgroundColor: _colorAbsent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete'),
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

  void _confirmDeleteSelectedDialog() {
    final count = controller.selectedStudentIdsForDelete.length;
    if (count == 0) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 430),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(Remix.error_warning_line, color: _colorAbsent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppHelper.translate('delete_selected'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: _textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          AppHelper.translate(
            'confirm_delete_selected_records',
            args: [count.toString()],
          ),
          style: TextStyle(fontSize: 12.5, color: _textSecondary, height: 1.4),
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
              controller.deleteSelectedStudentRecords();
            },
            backgroundColor: _colorAbsent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              "${AppHelper.translate('delete')} ($count)",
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

  void _confirmDeleteAllDialog({required bool onlyFiltered}) {
    final int count = onlyFiltered ? controller.filteredRecordedCount : controller.totalRecordedCount;
    if (count == 0) return;

    final currentSession = controller.availableSessions.firstWhereOrNull(
      (s) => s.id == controller.selectedSessionId.value,
    );
    final sessionTitle = currentSession?.title ?? AppHelper.translate('daily_attendance');
    final dateStr = DateFormat('dd MMM yyyy').format(controller.selectedDate.value);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 440),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(Remix.delete_bin_6_line, color: _colorAbsent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                onlyFiltered
                    ? AppHelper.translate(
                        'delete_filtered_records_count',
                        args: [count.toString()],
                      )
                    : AppHelper.translate('delete_all'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: _textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          onlyFiltered
              ? AppHelper.translate(
                  'confirm_delete_filtered_records_msg',
                  args: [count.toString(), sessionTitle, dateStr],
                )
              : AppHelper.translate(
                  'confirm_delete_all_records_msg',
                  args: [count.toString(), sessionTitle, dateStr],
                ),
          style: TextStyle(fontSize: 12.5, color: _textSecondary, height: 1.4),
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
              controller.deleteAllRecords(onlyFiltered: onlyFiltered);
            },
            backgroundColor: _colorAbsent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              "${AppHelper.translate('delete_all')} ($count)",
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

  void _showClassFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.75;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate("select_class"),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: _textPrimary,
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Icon(
                            Remix.close_line,
                            size: 16,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: _borderColor),
                Flexible(
                  child: Obx(
                    () => ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.availableClasses.length,
                      itemBuilder: (context, index) {
                        final className = controller.availableClasses[index];
                        final isSelected = controller.selectedClassFilter.value == className;

                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 2,
                          ),
                          title: Text(
                            className,
                            style: TextStyle(
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 13,
                              color: isSelected ? _primarySoft : _textPrimary,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Remix.check_line,
                                  color: _primarySoft,
                                  size: 18,
                                )
                              : null,
                          onTap: () {
                            controller.selectedClassFilter.value = className;
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMethodsBottomSheet() {
    final now = DateTime.now();
    final sel = controller.selectedDate.value;
    final isToday = sel.day == now.day && sel.month == now.month && sel.year == now.year;

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        isToday ? AppHelper.translate("select_attendance_method") : AppHelper.translate("only_available_today"),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          size: 16,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!isToday) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Remix.information_line,
                          size: 36,
                          color: _colorLate,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          AppHelper.translate(
                            "operational_attendance_tool_only_today",
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Builder(
                    builder: (_) {
                      final customSession = controller.selectedCustomSession;
                      final sessionTitle = controller.availableSessions
                          .firstWhereOrNull(
                            (s) => s.id == controller.selectedSessionId.value,
                          )
                          ?.title;
                      final canTeacherScan = customSession == null || customSession.allowsTeacherScan;
                      final canStudentScan = customSession == null || customSession.allowsStudentScan;

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (canTeacherScan)
                            _buildBottomSheetOption(
                              icon: Remix.qr_scan_2_line,
                              color: _primarySoft,
                              title: AppHelper.translate("scanner_station"),
                              subtitle: AppHelper.translate("admin_scans_id_card"),
                              onTap: () {
                                Navigator.pop(ctx);
                                AppRoutes.pushGlobalScreen(
                                  child: BarcodeAttendanceScreen(
                                    eventId: controller.selectedSessionId.value,
                                    eventTitle: sessionTitle,
                                  ),
                                ).then((_) => controller.refreshAllData());
                              },
                            ),
                          if (canTeacherScan && canStudentScan) const SizedBox(height: 10),
                          if (canStudentScan)
                            _buildBottomSheetOption(
                              icon: Remix.computer_line,
                              color: _colorPresent,
                              title: AppHelper.translate("qr_kiosk"),
                              subtitle: AppHelper.translate(
                                "open_fullscreen_qr_scan",
                              ),
                              onTap: () {
                                Navigator.pop(ctx);
                                AppRoutes.pushGlobalScreen(
                                  child: DynamicQrAttendanceScreen(
                                    eventId: controller.selectedSessionId.value,
                                    eventTitle: sessionTitle,
                                  ),
                                ).then((_) => controller.refreshAllData());
                              },
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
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
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 19),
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
            Icon(Remix.arrow_right_s_line, color: _textSecondary, size: 18),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);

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
          onPressed: () => Navigator.pop(context),
        ),
        title: Obx(() {
          final isEvent = controller.effectiveIsEventMode;
          final customTitle = controller.selectedCustomSession?.title;
          return Text(
            isEvent && customTitle != null && customTitle.isNotEmpty ? customTitle.toUpperCase() : AppHelper.translate("attendance_records_caps"),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _textSecondary,
              letterSpacing: 1.2,
            ),
          );
        }),
        actions: [
          Obx(() {
            if (!controller.canDeleteRecords || controller.totalRecordedCount == 0) {
              return const SizedBox.shrink();
            }
            final inSelect = controller.isSelectionMode.value;
            return IconButton(
              tooltip: AppHelper.translate('manage_delete_records'),
              icon: Icon(
                inSelect ? Remix.close_line : Remix.delete_bin_6_line,
                size: 18,
                color: inSelect ? _colorAbsent : _textSecondary,
              ),
              onPressed: () {
                if (inSelect) {
                  controller.toggleSelectionMode(force: false);
                } else {
                  _showDeleteManagementBottomSheet();
                }
              },
            );
          }),
          IconButton(
            tooltip: AppHelper.translate("reload_data"),
            icon: Icon(Remix.refresh_line, size: 18, color: _textSecondary),
            onPressed: () => controller.refreshAllData(forceRefreshStaticCache: true),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: Obx(() {
        if (controller.isSelectionMode.value && controller.canDeleteRecords) {
          final selectedCount = controller.selectedStudentIdsForDelete.length;
          if (selectedCount == 0) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: controller.isDeletingRecords.value ? null : _confirmDeleteSelectedDialog,
            backgroundColor: _colorAbsent,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            icon: const Icon(
              Remix.delete_bin_6_line,
              color: Colors.white,
              size: 17,
            ),
            label: Text(
              "${AppHelper.translate('delete_selected')} ($selectedCount)",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          );
        }

        if (controller.effectiveIsEventMode && controller.selectedCustomSession == null) {
          return const SizedBox.shrink();
        }

        final isCurrentSessionHoliday = !controller.effectiveIsEventMode && controller.isHolidayState.value;

        if (isCurrentSessionHoliday) return const SizedBox.shrink();

        if (controller.canScanCurrentSession) {
          return FloatingActionButton.extended(
            onPressed: _showMethodsBottomSheet,
            backgroundColor: _primarySoft,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            icon: const Icon(Remix.scan_2_line, color: Colors.white, size: 17),
            label: Text(
              AppHelper.translate("attendance_method"),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          );
        }
        return const SizedBox.shrink();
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

                final bool isEventMode = controller.effectiveIsEventMode;
                final bool hasNoEventOnDate = isEventMode && controller.availableSessions.isEmpty;
                final bool isCurrentSessionHoliday = !isEventMode && controller.isHolidayState.value;

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: TOP BAR, SESSION CHIPS (ONLY IN EVENT MODE) & ANALYTICS GRAPH ---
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
                            // Top Row: Date Picker + Compact Action Buttons (Zero Overflow on Mobile)
                            _buildTopActionRow(context, isMobile),

                            // HANYA TAMPILKAN TAB EVENT JIKA BERADA DI EVENT MODE (TIDAK TAMPIL DI DAILY MODE)
                            if (isEventMode && controller.availableSessions.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 32,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: controller.availableSessions.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                                  itemBuilder: (context, index) {
                                    final session = controller.availableSessions[index];
                                    final isSelected = controller.selectedSessionId.value == session.id;
                                    return GestureDetector(
                                      onTap: () => controller.changeSession(session.id),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected ? _textPrimary : _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isSelected ? _textPrimary : _borderColor,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              session.title,
                                              style: TextStyle(
                                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                color: isSelected ? _cardBg : _textSecondary,
                                                fontSize: 11,
                                              ),
                                            ),
                                            if (session.scheduleBadgeLabel != null) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 5,
                                                  vertical: 1.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? _cardBg.withOpacity(0.18) : _borderColor,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  session.scheduleBadgeLabel!,
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w600,
                                                    color: isSelected ? _cardBg : _textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],

                            const SizedBox(height: 14),

                            if (hasNoEventOnDate) _buildNoEventOnDateBanner() else if (isCurrentSessionHoliday) _buildHolidayBanner() else _buildCatchyAnalyticsAndFilterCard(isMobile),

                            // Banner Mode Pilih Siswa (Multi-Select Delete Bar)
                            Obx(() {
                              if (!controller.isSelectionMode.value || !controller.canDeleteRecords) {
                                return const SizedBox.shrink();
                              }
                              final selCount = controller.selectedStudentIdsForDelete.length;
                              final recFilteredCount = controller.filteredRecordedCount;
                              final allSelected = controller.isAllFilteredRecordedSelected;

                              return Container(
                                margin: const EdgeInsets.only(top: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _colorAbsent.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _colorAbsent.withOpacity(0.30),
                                  ),
                                ),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Remix.checkbox_circle_fill,
                                          size: 16,
                                          color: _colorAbsent,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          "$selCount ${AppHelper.translate('selected')}",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (recFilteredCount > 0)
                                          InkWell(
                                            onTap: controller.selectAllFilteredRecordedStudents,
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: _cardBg,
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(
                                                  color: _borderColor,
                                                ),
                                              ),
                                              child: Text(
                                                allSelected
                                                    ? AppHelper.translate(
                                                        'clear_all',
                                                      )
                                                    : "${AppHelper.translate('select_all')} ($recFilteredCount)",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: _textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (selCount > 0) ...[
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: _confirmDeleteSelectedDialog,
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: _colorAbsent,
                                                borderRadius: BorderRadius.circular(7),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Remix.delete_bin_6_line,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    "${AppHelper.translate('delete')} ($selCount)",
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () => controller.toggleSelectionMode(force: false),
                                          borderRadius: BorderRadius.circular(7),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _cardBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(
                                                color: _borderColor,
                                              ),
                                            ),
                                            child: Text(
                                              AppHelper.translate('cancel'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: _textSecondary,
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
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY SMART VIEW & SEARCH HEADER ---
                    if (!isCurrentSessionHoliday && !hasNoEventOnDate)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyFilterDelegate(
                          height: 98,
                          horizontalPadding: isMobile ? 16 : 24,
                          child: Container(
                            color: _cardBg,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Obx(() {
                                        final filteredCount = controller.filteredStudentRecords.length;
                                        final totalCount = controller.totalStudents.value;
                                        return Text(
                                          filteredCount == totalCount ? "${AppHelper.translate("student_list")} ($totalCount)" : "${AppHelper.translate("student_list")} ($filteredCount / $totalCount)",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                            color: _textPrimary,
                                          ),
                                        );
                                      }),
                                    ),
                                    const SizedBox(width: 8),
                                    // Smart View Mode Toggle: Ringkas vs Per Kelas
                                    Obx(() {
                                      final isByClass = controller.smartViewMode.value == 'by_class';
                                      return Container(
                                        padding: const EdgeInsets.all(2.5),
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildViewModeChip(
                                              label: "Ringkas",
                                              icon: Remix.list_check_2,
                                              active: !isByClass,
                                              onTap: () => controller.smartViewMode.value = 'compact',
                                            ),
                                            _buildViewModeChip(
                                              label: AppHelper.translate("smart_view_by_class"),
                                              icon: Remix.folders_line,
                                              active: isByClass,
                                              onTap: () => controller.smartViewMode.value = 'by_class',
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                    Obx(() {
                                      final hasFilter = controller.activeFilters.isNotEmpty || (controller.selectedClassFilter.value != controller.allClassesLabel);
                                      if (!hasFilter) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: InkWell(
                                          onTap: () {
                                            controller.toggleFilter('all');
                                            controller.selectedClassFilter.value = controller.allClassesLabel;
                                          },
                                          child: Text(
                                            AppHelper.translate("reset"),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _colorAbsent,
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: Obx(
                                          () => TextField(
                                            controller: _searchController,
                                            onChanged: (val) => controller.searchQuery.value = val,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: _textPrimary,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: AppHelper.translate(
                                                "search_student_name",
                                              ),
                                              hintStyle: TextStyle(
                                                fontSize: 11.5,
                                                color: _textSecondary,
                                              ),
                                              prefixIcon: Icon(
                                                Remix.search_line,
                                                size: 15,
                                                color: _textSecondary,
                                              ),
                                              suffixIcon: controller.searchQuery.value.isNotEmpty
                                                  ? IconButton(
                                                      icon: Icon(
                                                        Remix.close_circle_fill,
                                                        size: 15,
                                                        color: _textSecondary,
                                                      ),
                                                      onPressed: () {
                                                        _searchController.clear();
                                                        controller.searchQuery.value = '';
                                                      },
                                                    )
                                                  : null,
                                              filled: true,
                                              fillColor: _scaffoldBg,
                                              contentPadding: EdgeInsets.zero,
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(9),
                                                borderSide: BorderSide(
                                                  color: _borderColor,
                                                ),
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(9),
                                                borderSide: BorderSide(
                                                  color: _borderColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: _showClassFilterBottomSheet,
                                      borderRadius: BorderRadius.circular(9),
                                      child: Obx(() {
                                        final isFiltered = controller.selectedClassFilter.value != controller.allClassesLabel;
                                        return Container(
                                          height: 36,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isFiltered ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(9),
                                            border: Border.all(
                                              color: isFiltered ? _primarySoft.withOpacity(0.4) : _borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Remix.filter_3_line,
                                                size: 14,
                                                color: isFiltered ? _primarySoft : _textSecondary,
                                              ),
                                              const SizedBox(width: 5),
                                              ConstrainedBox(
                                                constraints: BoxConstraints(
                                                  maxWidth: isMobile ? 95 : 160,
                                                ),
                                                child: Text(
                                                  isFiltered
                                                      ? controller.selectedClassFilter.value
                                                      : AppHelper.translate(
                                                          "class",
                                                        ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: isFiltered ? _primarySoft : _textPrimary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // --- SECTION 3: SMART VIEW STUDENT LIST (COMPACT OR BY CLASS) ---
                    if (!isCurrentSessionHoliday && !hasNoEventOnDate)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 16 : 24,
                        ),
                        sliver: Obx(() {
                          if (controller.isFetchingRecords.value || controller.isDeletingRecords.value) {
                            return const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: Center(child: LoadingAnimationWidget()),
                              ),
                            );
                          }

                          final records = controller.filteredStudentRecords;
                          if (records.isEmpty) {
                            return SliverToBoxAdapter(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(40.0),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Remix.inbox_archive_line,
                                        size: 36,
                                        color: _textSecondary.withOpacity(0.3),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        AppHelper.translate("no_student_found"),
                                        style: TextStyle(
                                          color: _textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }

                          // MODE 1: SMART VIEW PER KELAS (ACCORDION UNTUK BIG DATA)
                          if (controller.smartViewMode.value == 'by_class') {
                            final grouped = controller.groupedByClass;
                            final classNames = grouped.keys.toList();

                            return SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final clsName = classNames[index];
                                  final clsRecords = grouped[clsName]!;
                                  return _buildClassGroupAccordion(
                                    clsName,
                                    clsRecords,
                                    isMobile,
                                  );
                                },
                                childCount: classNames.length,
                              ),
                            );
                          }

                          // MODE 2: DAFTAR RINGKAS (VIRTUALIZED SLIVER LIST)
                          return SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final data = records[index];
                                return _buildMinimalistStudentRow(
                                  data,
                                  isMobile: isMobile,
                                );
                              },
                              childCount: records.length,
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
  // TOP ACTION ROW (DATE PICKER + DELETE + RECAP SHORTCUT - MOBILE FRIENDLY)
  // ===========================================================================
  Widget _buildTopActionRow(BuildContext context, bool isMobile) {
    return Obx(() {
      final bool showDeleteBtn = controller.canDeleteRecords && controller.totalRecordedCount > 0;
      final bool inSelect = controller.isSelectionMode.value;
      final customSession = controller.selectedCustomSession;
      final bool canRecap = controller.canRecapCurrentSession;

      final String recapFullLabel = controller.effectiveIsEventMode ? AppHelper.translate('custom_attendance_recap') : AppHelper.translate('institution_recap');
      final String recapMobileLabel = AppHelper.translate('recap');

      return Row(
        children: [
          // 1. Date Picker Button
          InkWell(
            onTap: () => _pickDate(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 35,
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Remix.calendar_event_line,
                    size: 14,
                    color: _primarySoft,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    DateFormat('dd MMM yyyy').format(
                      controller.selectedDate.value,
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Remix.arrow_down_s_line,
                    size: 13,
                    color: _textSecondary,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 8),

          // 2. Right Action Buttons (Delete + Recap) - Responsive & Overflow-Free
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (showDeleteBtn) ...[
                  Flexible(
                    flex: 0,
                    child: Tooltip(
                      message: AppHelper.translate('delete_attendance'),
                      child: InkWell(
                        onTap: _showDeleteManagementBottomSheet,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 35,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 9 : 11,
                          ),
                          decoration: BoxDecoration(
                            color: inSelect ? _colorAbsent.withOpacity(0.14) : _colorAbsent.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _colorAbsent.withOpacity(0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.delete_bin_6_line,
                                size: 13.5,
                                color: _colorAbsent,
                              ),
                              const SizedBox(width: 4.5),
                              Text(
                                isMobile ? AppHelper.translate('delete') : AppHelper.translate('delete_attendance'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                  color: _colorAbsent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (canRecap) const SizedBox(width: 6),
                ],

                if (canRecap)
                  Flexible(
                    child: Tooltip(
                      message: recapFullLabel,
                      child: InkWell(
                        onTap: () {
                          if (controller.effectiveIsEventMode && customSession != null) {
                            AppRoutes.pushGlobalScreen(
                              child: CustomAttendanceRecapScreen(
                                initialSession: customSession,
                                initialDate: controller.selectedDate.value,
                              ),
                            ).then((_) => controller.refreshAllData());
                          } else if (!controller.effectiveIsEventMode) {
                            AppRoutes.pushGlobalScreen(
                              child: const InstitutionAttendanceRecapScreen(),
                            ).then((_) => controller.refreshAllData());
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 35,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 10 : 12,
                          ),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _primarySoft.withOpacity(0.30),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.file_list_3_line,
                                size: 14,
                                color: _primarySoft,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  isMobile ? recapMobileLabel : recapFullLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11.5,
                                    color: _primarySoft,
                                  ),
                                ),
                              ),
                              if (isMobile) ...[
                                const SizedBox(width: 2),
                                Icon(
                                  Remix.arrow_right_s_line,
                                  size: 13.5,
                                  color: _primarySoft,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildViewModeChip({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11.5,
              color: active ? _textPrimary : _textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? _textPrimary : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoEventOnDateBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          Icon(Remix.calendar_event_line, size: 42, color: _colorLate),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("event_not_scheduled_on_date"),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate("no_active_custom_session_on_date", args: [DateFormat('EEEE, dd MMM yyyy').format(controller.selectedDate.value)]),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: _textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHolidayBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          Icon(Remix.calendar_check_line, size: 42, color: _colorPresent),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("holiday_label"),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate("no_daily_attendance_holiday"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: _textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // CATCHY VISUAL ANALYTICS CARD (DYNAMIC TIME HISTOGRAM + CHECK-IN/OUT RING)
  // ===========================================================================
  Widget _buildCatchyAnalyticsAndFilterCard(bool isMobile) {
    return Obx(() {
      final int total = controller.totalStudents.value;
      final int inPresent = controller.inPresentCount.value;
      final int inLate = controller.inLateCount.value;
      final int inAbsent = controller.inAbsentCount.value;

      final int outPresent = controller.outPresentCount.value;
      final int outEarly = controller.outEarlyCount.value;
      final int outAbsent = controller.outAbsentCount.value;

      final bool reqCheckOut = controller.currentSessionRequiresCheckOut;

      final int totalCheckedIn = inPresent + inLate;
      final int totalCheckedOut = outPresent + outEarly;
      final int checkInRate = total > 0 ? ((totalCheckedIn / total) * 100).round() : 0;
      final int checkOutRate = total > 0 ? ((totalCheckedOut / total) * 100).round() : 0;

      final buckets = controller.arrivalDistributionBuckets;
      final String timeWindowStr = controller.activeSessionTimeWindowLabel;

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
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Dual Concentric Ring: Outer = Check-In, Inner = Check-Out
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(72, 72),
                        painter: _DualCheckInOutRingPainter(
                          total: total,
                          inOnTime: inPresent,
                          inLate: inLate,
                          outOnTime: reqCheckOut ? outPresent : 0,
                          outEarly: reqCheckOut ? outEarly : 0,
                          isDark: _isDark,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "$checkInRate%",
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate("check_in_short"),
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

                // Progress Comparison Bars (Check-In & Check-Out / Jadwal Sesi)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProgressComparisonRow(
                        label: AppHelper.translate("check_in_short"),
                        doneCount: totalCheckedIn,
                        total: total,
                        ratePercent: checkInRate,
                        primaryRatio: total > 0 ? inPresent / total : 0,
                        secondaryRatio: total > 0 ? inLate / total : 0,
                        primaryColor: _colorPresent,
                        secondaryColor: _colorLate,
                      ),
                      const SizedBox(height: 10),
                      if (reqCheckOut)
                        _buildProgressComparisonRow(
                          label: AppHelper.translate("check_out_short"),
                          doneCount: totalCheckedOut,
                          total: total,
                          ratePercent: checkOutRate,
                          primaryRatio: total > 0 ? outPresent / total : 0,
                          secondaryRatio: total > 0 ? outEarly / total : 0,
                          primaryColor: _primarySoft,
                          secondaryColor: _colorSick,
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _cardBg,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.time_line,
                                size: 12.5,
                                color: _primarySoft,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  "${AppHelper.translate('session')}: $timeWindowStr (1x Tap)",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: _textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Desktop / Tablet: Dynamic Arrival Time Mini Histogram
                if (!isMobile) ...[
                  const SizedBox(width: 18),
                  Container(
                    width: 1,
                    height: 58,
                    color: _borderColor,
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 210,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Distribusi Jam",
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              timeWindowStr,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: _primarySoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 44,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _ArrivalHistogramPainter(
                              buckets: buckets,
                              onTimeColor: _colorPresent,
                              lateColor: _colorLate,
                              textColor: _textSecondary,
                              isDark: _isDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),

            // Mobile: Show Dynamic Arrival Time Histogram
            if (isMobile) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: _borderColor),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      "Grafik Jam Kedatangan ($timeWindowStr)",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildLegendDot(_colorPresent, "Tepat"),
                      const SizedBox(width: 8),
                      _buildLegendDot(_colorLate, AppHelper.translate("late_short")),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 42,
                width: double.infinity,
                child: CustomPaint(
                  painter: _ArrivalHistogramPainter(
                    buckets: buckets,
                    onTimeColor: _colorPresent,
                    lateColor: _colorLate,
                    textColor: _textSecondary,
                    isDark: _isDark,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),

            // Interactive Filter Chips (Check-In, Cross-Check Bolos vs Tidak Masuk Sekolah, & Check-Out)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterMetricChip(
                    keyId: 'in_present',
                    label: AppHelper.translate('on_time_check_in_chip'),
                    count: inPresent,
                    dotColor: _colorPresent,
                  ),
                  const SizedBox(width: 6),
                  _buildFilterMetricChip(
                    keyId: 'in_late',
                    label: AppHelper.translate('late_check_in_chip'),
                    count: inLate,
                    dotColor: _colorLate,
                  ),
                  const SizedBox(width: 6),
                  _buildFilterMetricChip(
                    keyId: 'in_absent',
                    label: controller.effectiveIsEventMode ? AppHelper.translate('not_attending_activity_chip') : AppHelper.translate('not_checked_in_yet_chip'),
                    count: inAbsent,
                    dotColor: _colorAbsent,
                  ),
                  if (controller.effectiveIsEventMode) ...[
                    Container(
                      width: 1,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: _borderColor,
                    ),
                    _buildFilterMetricChip(
                      keyId: 'skipping_activity',
                      label: AppHelper.translate('skipping_activity_badge'),
                      count: controller.skippingActivityCount.value,
                      dotColor: const Color(0xFFE11D48),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterMetricChip(
                      keyId: 'absent_from_school',
                      label: AppHelper.translate('absent_from_school_badge'),
                      count: controller.absentFromSchoolCount.value,
                      dotColor: const Color(0xFF64748B),
                    ),
                    if (controller.excusedInEventCount.value > 0) ...[
                      const SizedBox(width: 6),
                      _buildFilterMetricChip(
                        keyId: 'excused_in_event',
                        label: AppHelper.translate('excused_or_sick_chip'),
                        count: controller.excusedInEventCount.value,
                        dotColor: _colorPerm,
                      ),
                    ],
                  ],
                  if (reqCheckOut) ...[
                    Container(
                      width: 1,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: _borderColor,
                    ),
                    _buildFilterMetricChip(
                      keyId: 'out_present',
                      label: AppHelper.translate('on_time_check_out_chip'),
                      count: outPresent,
                      dotColor: _primarySoft,
                    ),
                    const SizedBox(width: 6),
                    _buildFilterMetricChip(
                      keyId: 'out_early',
                      label: AppHelper.translate('early_check_out_chip'),
                      count: outEarly,
                      dotColor: _colorSick,
                    ),
                    const SizedBox(width: 6),
                    _buildFilterMetricChip(
                      keyId: 'out_absent',
                      label: AppHelper.translate('not_checked_out_yet_chip'),
                      count: outAbsent,
                      dotColor: Colors.grey,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildLegendDot(Color color, String text) {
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
          text,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressComparisonRow({
    required String label,
    required int doneCount,
    required int total,
    required int ratePercent,
    required double primaryRatio,
    required double secondaryRatio,
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              "$doneCount/$total ($ratePercent%)",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: _textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 6,
            width: double.infinity,
            child: CustomPaint(
              painter: _StackedProgressBarPainter(
                primaryRatio: primaryRatio,
                secondaryRatio: secondaryRatio,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                isDark: _isDark,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterMetricChip({
    required String keyId,
    required String label,
    required int count,
    required Color dotColor,
  }) {
    final bool isSelected = controller.activeFilters.contains(keyId);

    return InkWell(
      onTap: () => controller.toggleFilter(keyId),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected ? dotColor.withOpacity(0.12) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? dotColor.withOpacity(0.55) : _borderColor,
          ),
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
              "$label ($count)",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? dotColor : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SMART VIEW: COLLAPSIBLE CLASS GROUP ACCORDION (UNTUK BIG DATA)
  // ===========================================================================
  Widget _buildClassGroupAccordion(
    String className,
    List<Map<String, dynamic>> records,
    bool isMobile,
  ) {
    return Obx(() {
      final bool isExpanded = controller.expandedClassGroups.contains(className);
      final summary = controller.getClassSummary(records);
      final bool hasClassRecorded = records.any((r) => r['has_record'] == true);
      final bool isClassAllSelected = controller.isClassAllRecordedSelected(records);

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          children: [
            InkWell(
              onTap: () => controller.toggleClassGroup(className),
              borderRadius: BorderRadius.circular(13),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    if (controller.isSelectionMode.value && controller.canDeleteRecords && hasClassRecorded) ...[
                      InkWell(
                        onTap: () => controller.toggleSelectClassRecordedStudents(
                          records,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Icon(
                            isClassAllSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                            size: 18,
                            color: isClassAllSelected ? _colorAbsent : _textSecondary,
                          ),
                        ),
                      ),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        className,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: _textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "${summary.total} ${AppHelper.translate('students')}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildMiniCounterDot(_colorPresent, summary.inPresent),
                    const SizedBox(width: 8),
                    if (summary.inLate > 0) ...[
                      _buildMiniCounterDot(_colorLate, summary.inLate),
                      const SizedBox(width: 8),
                    ],
                    _buildMiniCounterDot(_colorAbsent, summary.inAbsent),
                    const SizedBox(width: 8),
                    Icon(
                      isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                      size: 17,
                      color: _textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded) ...[
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: records
                      .map(
                        (data) => _buildMinimalistStudentRow(
                          data,
                          isMobile: isMobile,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildMiniCounterDot(Color color, int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3.5),
        Text(
          "$count",
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // MINIMALIST & EASY-TO-UNDERSTAND STUDENT ROW
  // ===========================================================================
  Widget _buildMinimalistStudentRow(
    Map<String, dynamic> data, {
    bool isMobile = false,
  }) {
    final String studentId = (data['student_id'] ?? '').toString();
    final String status = (data['status'] ?? 'absent').toString();
    final bool hasRecord = data['has_record'] == true;
    final bool hasCheckedIn = data['check_in_time'] != null;
    final bool hasCheckedOut = data['check_out_time'] != null;

    Color statusDotColor = _colorAbsent;
    if (hasCheckedIn) {
      if (status == 'late' || status == 'late_and_early' || data['check_in_status'] == 'late') {
        statusDotColor = _colorLate;
      } else {
        statusDotColor = _colorPresent;
      }
    }

    final String inTimeStr = hasCheckedIn ? DateFormat('HH:mm').format((data['check_in_time'] as Timestamp).toDate()) : '--:--';

    final String outTimeStr = hasCheckedOut ? DateFormat('HH:mm').format((data['check_out_time'] as Timestamp).toDate()) : '--:--';

    final String name = (data['name'] ?? '-').toString();
    final String className = (data['class_name'] ?? '-').toString();
    final String? scannedBy = data['scanned_by'] as String?;

    return Obx(() {
      final bool inSelectMode = controller.isSelectionMode.value;
      final bool canDelete = controller.canDeleteRecords;
      final bool isSelected = controller.selectedStudentIdsForDelete.contains(studentId);
      final bool reqCheckOut = controller.currentSessionRequiresCheckOut;

      return InkWell(
        onTap: (inSelectMode && canDelete && hasRecord) ? () => controller.toggleSelectStudentForDelete(studentId) : null,
        onLongPress: (canDelete && hasRecord && !inSelectMode)
            ? () {
                controller.toggleSelectionMode(force: true);
                controller.toggleSelectStudentForDelete(studentId);
              }
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isSelected ? _colorAbsent.withOpacity(0.05) : Colors.transparent,
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            children: [
              if (inSelectMode && canDelete) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(
                    !hasRecord ? Remix.checkbox_blank_circle_line : (isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line),
                    size: 18,
                    color: !hasRecord ? _textSecondary.withOpacity(0.22) : (isSelected ? _colorAbsent : _textSecondary),
                  ),
                ),
              ],

              // Clean Initial Avatar with Status Dot
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 35,
                    height: 35,
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _borderColor),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: statusDotColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: _cardBg, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(width: isMobile ? 9 : 11),

              // Student Name, Class & Scanner Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: isMobile ? 12.5 : 13,
                        color: _textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          className,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        if (scannedBy != null && scannedBy.isNotEmpty) ...[
                          Text(
                            " • ",
                            style: TextStyle(fontSize: 10, color: _textSecondary),
                          ),
                          Flexible(
                            child: Text(
                              "${AppHelper.translate("via_label")} $scannedBy",
                              style: TextStyle(
                                fontSize: 10,
                                color: _textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (controller.effectiveIsEventMode && (data['is_skipping_activity'] == true || data['is_absent_from_school'] == true || data['is_excused_event'] == true)) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (data['is_skipping_activity'] == true)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48).withOpacity(0.10),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFFE11D48).withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Remix.error_warning_line,
                                    size: 10.5,
                                    color: Color(0xFFE11D48),
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    AppHelper.translate(
                                      'skipping_activity_while_at_school',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFFE11D48),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (data['is_absent_from_school'] == true)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF64748B).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFF64748B).withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Remix.user_unfollow_line,
                                    size: 10.5,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    AppHelper.translate(
                                      'absent_from_school_and_activity',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (data['is_excused_event'] == true)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _colorPerm.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: _colorPerm.withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.file_shield_2_line,
                                    size: 10.5,
                                    color: _colorPerm,
                                  ),
                                  const SizedBox(width: 3.5),
                                  Flexible(
                                    child: Text(
                                      (data['excused_reason'] != null && data['excused_reason'].toString().isNotEmpty) ? data['excused_reason'].toString() : AppHelper.translate('permission'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w500,
                                        color: _colorPerm,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: isMobile ? 6 : 8),

              // Clear Side-by-Side Check-In & Check-Out Time Pills + Tombol Hapus Individu (Admin)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTimeTapPill(
                    label: AppHelper.translate("check_in_short"),
                    timeStr: inTimeStr,
                    hasTapped: hasCheckedIn,
                    rawStatus: data['check_in_status'] as String?,
                    isCheckOut: false,
                    isMobile: isMobile,
                  ),
                  if (reqCheckOut) ...[
                    SizedBox(width: isMobile ? 5 : 6),
                    _buildTimeTapPill(
                      label: AppHelper.translate("check_out_short"),
                      timeStr: outTimeStr,
                      hasTapped: hasCheckedOut,
                      rawStatus: data['check_out_status'] as String?,
                      isCheckOut: true,
                      isMobile: isMobile,
                    ),
                  ],
                  if (canDelete && hasRecord && !inSelectMode) ...[
                    SizedBox(width: isMobile ? 5 : 6),
                    InkWell(
                      onTap: () => _confirmDeleteSingleDialog(studentId, name),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: EdgeInsets.all(isMobile ? 5 : 6),
                        decoration: BoxDecoration(
                          color: _colorAbsent.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: _colorAbsent.withOpacity(0.22),
                          ),
                        ),
                        child: Icon(
                          Remix.delete_bin_6_line,
                          size: isMobile ? 12.5 : 13.5,
                          color: _colorAbsent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildTimeTapPill({
    required String label,
    required String timeStr,
    required bool hasTapped,
    required String? rawStatus,
    required bool isCheckOut,
    bool isMobile = false,
  }) {
    Color dotColor = Colors.grey;
    String statusText = "Belum";

    if (hasTapped) {
      if (!isCheckOut) {
        if (rawStatus == 'late' || rawStatus == 'late_and_early') {
          dotColor = _colorLate;
          statusText = AppHelper.translate("late_short");
        } else {
          dotColor = _colorPresent;
          statusText = "Tepat";
        }
      } else {
        if (rawStatus == 'early' || rawStatus == 'late_and_early') {
          dotColor = _colorSick;
          statusText = AppHelper.translate("early_short");
        } else {
          dotColor = _primarySoft;
          statusText = "Tepat";
        }
      }
    }

    return Container(
      width: isMobile ? 58 : 66,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 6 : 7,
        vertical: isMobile ? 4.5 : 5,
      ),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: isMobile ? 8 : 8.5,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: hasTapped ? dotColor : _textSecondary.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            timeStr,
            style: TextStyle(
              fontSize: isMobile ? 11 : 11.5,
              fontWeight: FontWeight.w700,
              color: hasTapped ? _textPrimary : _textSecondary,
            ),
          ),
          Text(
            statusText,
            style: TextStyle(
              fontSize: isMobile ? 8 : 8.5,
              fontWeight: FontWeight.w600,
              color: hasTapped ? dotColor : _textSecondary.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTERS: DUAL CONCENTRIC RING, STACKED PROGRESS & ARRIVAL HISTOGRAM
// =============================================================================
class _DualCheckInOutRingPainter extends CustomPainter {
  final int total;
  final int inOnTime;
  final int inLate;
  final int outOnTime;
  final int outEarly;
  final bool isDark;

  _DualCheckInOutRingPainter({
    required this.total,
    required this.inOnTime,
    required this.inLate,
    required this.outOnTime,
    required this.outEarly,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Color trackColor = (isDark ? Colors.white : Colors.black).withOpacity(0.07);

    // Outer Ring (Check-In)
    const double outerStroke = 5.5;
    final Rect outerRect = const Offset(outerStroke / 2, outerStroke / 2) & Size(size.width - outerStroke, size.height - outerStroke);

    // Inner Ring (Check-Out)
    const double innerStroke = 4.5;
    const double gap = 4.0;
    final double innerInset = outerStroke + gap + innerStroke / 2;
    final Rect innerRect = Offset(innerInset, innerInset) & Size(size.width - innerInset * 2, size.height - innerInset * 2);

    final Paint outerTrack = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStroke;

    final Paint innerTrack = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = innerStroke;

    canvas.drawArc(outerRect, 0, math.pi * 2, false, outerTrack);
    canvas.drawArc(innerRect, 0, math.pi * 2, false, innerTrack);

    if (total <= 0) return;

    // Draw Outer Ring (Check-In: Emerald + Orange)
    double startOuter = -math.pi / 2;
    if (inOnTime > 0) {
      final sweep = (inOnTime / total) * math.pi * 2;
      canvas.drawArc(
        outerRect,
        startOuter,
        sweep,
        false,
        Paint()
          ..color = const Color(0xFF10B981)
          ..style = PaintingStyle.stroke
          ..strokeWidth = outerStroke
          ..strokeCap = StrokeCap.butt,
      );
      startOuter += sweep;
    }
    if (inLate > 0) {
      final sweep = (inLate / total) * math.pi * 2;
      canvas.drawArc(
        outerRect,
        startOuter,
        sweep,
        false,
        Paint()
          ..color = const Color(0xFFF97316)
          ..style = PaintingStyle.stroke
          ..strokeWidth = outerStroke
          ..strokeCap = StrokeCap.butt,
      );
    }

    // Draw Inner Ring (Check-Out: Indigo + Amber)
    double startInner = -math.pi / 2;
    if (outOnTime > 0) {
      final sweep = (outOnTime / total) * math.pi * 2;
      canvas.drawArc(
        innerRect,
        startInner,
        sweep,
        false,
        Paint()
          ..color = const Color(0xFF4F46E5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = innerStroke
          ..strokeCap = StrokeCap.butt,
      );
      startInner += sweep;
    }
    if (outEarly > 0) {
      final sweep = (outEarly / total) * math.pi * 2;
      canvas.drawArc(
        innerRect,
        startInner,
        sweep,
        false,
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = innerStroke
          ..strokeCap = StrokeCap.butt,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DualCheckInOutRingPainter oldDelegate) => true;
}

class _StackedProgressBarPainter extends CustomPainter {
  final double primaryRatio;
  final double secondaryRatio;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isDark;

  _StackedProgressBarPainter({
    required this.primaryRatio,
    required this.secondaryRatio,
    required this.primaryColor,
    required this.secondaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bgPaint = Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.07);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final double pW = (size.width * primaryRatio).clamp(0.0, size.width);
    final double sW = (size.width * secondaryRatio).clamp(0.0, size.width - pW);

    if (pW > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, pW, size.height),
        Paint()..color = primaryColor,
      );
    }
    if (sW > 0) {
      canvas.drawRect(
        Rect.fromLTWH(pW, 0, sW, size.height),
        Paint()..color = secondaryColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StackedProgressBarPainter oldDelegate) => true;
}

class _ArrivalHistogramPainter extends CustomPainter {
  final List<({String label, int onTime, int late})> buckets;
  final Color onTimeColor;
  final Color lateColor;
  final Color textColor;
  final bool isDark;

  _ArrivalHistogramPainter({
    required this.buckets,
    required this.onTimeColor,
    required this.lateColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const double labelH = 13.0;
    final double chartH = size.height - labelH - 3;
    final int n = buckets.length;
    final double slotW = size.width / n;
    final double barW = math.min(14.0, slotW * 0.46);

    int maxCount = 1;
    for (final b in buckets) {
      final tot = b.onTime + b.late;
      if (tot > maxCount) maxCount = tot;
    }

    for (int i = 0; i < n; i++) {
      final b = buckets[i];
      final double cx = (i + 0.5) * slotW;
      final Rect trackRect = Rect.fromLTWH(cx - barW / 2, 0, barW, chartH);

      canvas.drawRRect(
        RRect.fromRectAndRadius(trackRect, const Radius.circular(3.5)),
        Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06),
      );

      final int tot = b.onTime + b.late;
      if (tot > 0) {
        final double totH = (tot / maxCount) * chartH;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, chartH - totH, barW, totH),
            const Radius.circular(3.5),
          ),
          Paint()..color = lateColor,
        );

        if (b.onTime > 0) {
          final double onH = (b.onTime / maxCount) * chartH;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(cx - barW / 2, chartH - onH, barW, onH),
              const Radius.circular(3.5),
            ),
            Paint()..color = onTimeColor,
          );
        }
      }

      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(cx - tp.width / 2, chartH + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _ArrivalHistogramPainter oldDelegate) => true;
}

class _StickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  final double horizontalPadding;

  _StickyFilterDelegate({
    required this.child,
    required this.height,
    this.horizontalPadding = 20,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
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
    return oldDelegate.height != height || oldDelegate.horizontalPadding != horizontalPadding || oldDelegate.child != child;
  }
}
