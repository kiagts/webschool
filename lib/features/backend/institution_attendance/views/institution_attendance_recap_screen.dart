import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/institution_attendance_recap_controller.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

class InstitutionAttendanceRecapScreen extends StatefulWidget {
  const InstitutionAttendanceRecapScreen({super.key});

  @override
  State<InstitutionAttendanceRecapScreen> createState() => _InstitutionAttendanceRecapScreenState();
}

class _InstitutionAttendanceRecapScreenState extends State<InstitutionAttendanceRecapScreen> {
  late InstitutionAttendanceRecapController controller;

  // --- FUTURISTIC SOFT PASTEL PALETTE ---
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _colorPresent = const Color(0xFF2DD4BF);
  final Color _colorAbsent = const Color(0xFFE56A63);
  final Color _colorPerm = const Color(0xFF818CF8);
  final Color _colorSick = const Color(0xFFFBBF24);
  final Color _colorLate = const Color(0xFFF9AC53);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF4F7FC);
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceRecapController(context: context));
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceRecapController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(primary: Theme.of(context).primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showEditStatusBottomSheet(String studentId, AttendanceStudentDetail detail) {
    String localStatus = detail.finalStatus;
    final noteTextController = TextEditingController(text: detail.notes ?? '');

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Text(
                detail.name,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _textPrimary),
              ),
              const SizedBox(height: 4),
              Text("${AppHelper.translate('class')}: ${detail.className}", style: TextStyle(fontSize: 12, color: _textSecondary)),
              const SizedBox(height: 24),

              Text(
                AppHelper.translate('change_attendance_status'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary),
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                      {'label': AppHelper.translate('present'), 'value': 'present', 'color': _colorPresent},
                      {'label': AppHelper.translate('late'), 'value': 'late', 'color': _colorLate},
                      {'label': AppHelper.translate('early'), 'value': 'early', 'color': Colors.blue},
                      {'label': AppHelper.translate('permission'), 'value': 'permission', 'color': _colorPerm},
                      {'label': AppHelper.translate('sick'), 'value': 'sick', 'color': _colorSick},
                      {'label': AppHelper.translate('absent'), 'value': 'absent', 'color': _colorAbsent},
                    ].map((item) {
                      final isSelected = localStatus == item['value'];
                      final activeColor = item['color'] as Color;
                      return GestureDetector(
                        onTap: () => setModalState(() => localStatus = item['value'] as String),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? activeColor.withOpacity(0.12) : _scaffoldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSelected ? activeColor.withOpacity(0.5) : _borderColor),
                          ),
                          child: Text(
                            item['label'] as String,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              color: isSelected ? activeColor : _textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 24),

              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('additional_notes'),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSecondary),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteTextController,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('enter_reason_for_leave'),
                      hintStyle: TextStyle(fontSize: 12, color: _textSecondary.withOpacity(0.5)),
                      filled: true,
                      fillColor: _scaffoldBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),

              Align(
                alignment: Alignment.centerRight,
                child: DynamicButton(
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.updateStudentStatus(studentId, localStatus, noteTextController.text);
                  },
                  backgroundColor: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(12),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  builder: (_) => Text(
                    AppHelper.translate('apply'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSyncOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('sync_options'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textPrimary),
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate('select_sync_method'), style: TextStyle(color: _textSecondary, fontSize: 12)),
              const SizedBox(height: 24),

              _buildSyncOptionTile(
                title: AppHelper.translate('soft_sync'),
                subtitle: AppHelper.translate('soft_sync_desc'),
                icon: Remix.refresh_line,
                color: Colors.blue,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(isFinal: false, isHardSync: false);
                },
              ),
              const SizedBox(height: 12),

              _buildSyncOptionTile(
                title: AppHelper.translate('hard_sync'),
                subtitle: AppHelper.translate('hard_sync_desc'),
                icon: Remix.refresh_fill,
                color: Colors.redAccent,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(isFinal: false, isHardSync: true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncOptionTile({required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: _textSecondary, fontSize: 11)),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 18, color: color.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  // --- REUSABLE PILL WIDGETS ---
  Widget _buildPillFilter({required IconData icon, required String text, required VoidCallback onTap, bool isPrimary = false, Color? customColor}) {
    final color = customColor ?? _primarySoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isPrimary ? color.withOpacity(0.1) : (_isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: isPrimary ? color.withOpacity(0.3) : Colors.transparent, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isPrimary ? color : _textPrimary),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: isPrimary ? color : _textPrimary, letterSpacing: 0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentFilter(String title, String mode) {
    final isSelected = controller.filterMode.value == mode;
    return InkWell(
      onTap: () => controller.changeFilter(mode),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? _cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))] : [],
        ),
        child: Text(
          title,
          style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600, color: isSelected ? _primarySoft : _textSecondary),
        ),
      ),
    );
  }

  Widget _buildCompactStatCard(double width, String label, int value, IconData icon, Color color) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(height: 10),
          Text(
            value.toString(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _textPrimary),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String? rawStatus) {
    if (rawStatus == null) return Text("-", style: TextStyle(fontSize: 10, color: _textSecondary));

    String text = "Tepat";
    Color color = _colorPresent;

    if (rawStatus == 'late') {
      text = "Telat";
      color = _colorLate;
    } else if (rawStatus == 'early') {
      text = "Cepat";
      color = _colorSick;
    } else if (rawStatus == 'late_checkout') {
      text = "Lembur";
      color = _colorPerm;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color),
      ),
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
          final clsName = controller.selectedClass.value?.name;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                (clsName != null ? "${AppHelper.translate('recap')}: $clsName" : AppHelper.translate('general_recap_ledger')).toUpperCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSecondary, letterSpacing: 1.5),
              ),
              if (hasData) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isFinalized ? _colorPresent.withOpacity(0.1) : _colorLate.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: isFinalized ? _colorPresent.withOpacity(0.3) : _colorLate.withOpacity(0.3)),
                  ),
                  child: Text(
                    isFinalized ? AppHelper.translate('final').toUpperCase() : AppHelper.translate('draft').toUpperCase(),
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: isFinalized ? _colorPresent : _colorLate, letterSpacing: 0.5),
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
                    icon: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 18),
                    tooltip: AppHelper.translate('delete_recap'),
                    onPressed: _showDeleteConfirmationDialog,
                  ),
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: _colorLate,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        builder: (_) => Row(
                          children: [
                            const Icon(Remix.save_3_line, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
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
        if (controller.isLoading.value || !isMobile || controller.selectedClass.value == null) return const SizedBox.shrink();
        final isFinalized = controller.currentRecap.value?.isFinalized == true;
        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

        if (isFinalized || isCurrentSessionHoliday) return const SizedBox.shrink();

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: _primarySoft,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          icon: const Icon(Remix.download_cloud_2_line, color: Colors.white, size: 18),
          label: Text(
            AppHelper.translate('sync'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
          ),
        );
      }),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // COMPACT WIDTH
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _isDark ? Colors.white10 : _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // --- SECTION 1: HEADER & STATS ---
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _buildPillFilter(
                                  icon: Remix.calendar_event_line,
                                  text: DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                  isPrimary: true,
                                  onTap: () => _pickDate(context),
                                ),
                                const Spacer(),
                                Obx(() {
                                  final isFinalized = controller.currentRecap.value?.isFinalized == true;
                                  final hasData = controller.currentRecap.value != null;
                                  final classSelected = controller.selectedClass.value != null;
                                  final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                                  final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                                  if (!classSelected || isCurrentSessionHoliday) return const SizedBox.shrink();

                                  return Row(
                                    children: [
                                      if (isFinalized)
                                        DynamicButton(
                                          onTap: () => controller.unfinalizeRecap(),
                                          backgroundColor: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(10),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(Remix.lock_unlock_line, size: 14, color: _textSecondary),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('unfinalize'),
                                                style: TextStyle(color: _textSecondary, fontWeight: FontWeight.w600, fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (!isFinalized && hasData) ...[
                                        DynamicButton(
                                          onTap: () => controller.finalizeRecap(),
                                          backgroundColor: _colorPresent,
                                          borderRadius: BorderRadius.circular(10),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          builder: (_) => Row(
                                            children: [
                                              const Icon(Remix.lock_2_line, size: 14, color: Colors.white),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppHelper.translate('finalize'),
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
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
                                          borderRadius: BorderRadius.circular(10),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          builder: (_) => Row(
                                            children: [
                                              Icon(hasData ? Remix.refresh_line : Remix.download_cloud_2_line, size: 14, color: Colors.white),
                                              const SizedBox(width: 4),
                                              Text(
                                                hasData ? AppHelper.translate('sync') : AppHelper.translate('pull_data'),
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                            const SizedBox(height: 24),

                            Obx(() {
                              if (controller.availableSessions.length > 1) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('session_and_event_schedule'),
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textPrimary),
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 36,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: controller.availableSessions.length,
                                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                                        itemBuilder: (context, index) {
                                          return Obx(() {
                                            final session = controller.availableSessions[index];
                                            final isSelected = controller.selectedSessionId.value == session.id;
                                            return GestureDetector(
                                              onTap: () => controller.changeSession(session.id),
                                              child: AnimatedContainer(
                                                duration: const Duration(milliseconds: 200),
                                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? _primarySoft : _borderColor,
                                                  borderRadius: BorderRadius.circular(20),
                                                  boxShadow: isSelected ? [BoxShadow(color: _primarySoft.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 3))] : [],
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  session.title,
                                                  style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : _textSecondary),
                                                ),
                                              ),
                                            );
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                  ],
                                );
                              }
                              return const SizedBox.shrink();
                            }),

                            if (controller.availableClasses.isNotEmpty) ...[
                              Text(
                                AppHelper.translate('class'),
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textPrimary),
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: controller.availableClasses.map((cls) {
                                    final isSelected = controller.selectedClass.value?.id == cls.id;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8.0),
                                      child: InkWell(
                                        onTap: () => controller.changeClass(cls),
                                        borderRadius: BorderRadius.circular(20),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: isSelected ? _primarySoft : _cardBg,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: isSelected ? _primarySoft : _borderColor),
                                            boxShadow: isSelected ? [BoxShadow(color: _primarySoft.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3))] : [],
                                          ),
                                          child: Text(
                                            cls.name ?? AppHelper.translate('unknown'),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                              color: isSelected ? Colors.white : _textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],

                            Obx(() {
                              final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                              final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                              if (controller.selectedClass.value != null && !isCurrentSessionHoliday) {
                                return LayoutBuilder(
                                  builder: (context, constraints) {
                                    final r = controller.currentRecap.value;
                                    final double spacing = 12.0;
                                    final int crossAxisCount = ResponsiveBuilder.isMobile(context) ? 3 : 6;
                                    final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

                                    return Wrap(
                                      spacing: spacing,
                                      runSpacing: spacing,
                                      children: [
                                        _buildCompactStatCard(width, AppHelper.translate('present'), r?.presentCount ?? 0, Remix.check_line, _colorPresent),
                                        _buildCompactStatCard(width, AppHelper.translate('early'), r?.earlyCount ?? 0, Remix.skip_up_line, Colors.blue),
                                        _buildCompactStatCard(width, AppHelper.translate('late'), r?.lateCount ?? 0, Remix.time_line, _colorLate),
                                        _buildCompactStatCard(width, AppHelper.translate('permission'), r?.permitCount ?? 0, Remix.information_line, _colorPerm),
                                        _buildCompactStatCard(width, AppHelper.translate('sick'), r?.sickCount ?? 0, Remix.capsule_line, _colorSick),
                                        _buildCompactStatCard(width, AppHelper.translate('absent'), r?.absentCount ?? 0, Remix.close_line, _colorAbsent),
                                      ],
                                    );
                                  },
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY FILTERS ---
                    Obx(() {
                      final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                      final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                      if (controller.selectedClass.value != null && !isCurrentSessionHoliday) {
                        return SliverPersistentHeader(
                          pinned: true,
                          delegate: _StickyFilterDelegate(
                            height: 120, // Ketinggian area sticky
                            child: Container(
                              color: _cardBg,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Text(AppHelper.translate('student_list'), style: TextStyle(fontWeight: FontWeight.w600)),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildSegmentFilter(AppHelper.translate('all'), "all"),
                                            _buildSegmentFilter(AppHelper.translate('present'), "present"),
                                            _buildSegmentFilter(AppHelper.translate('absent'), "absent"),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 38,
                                    child: TextField(
                                      onChanged: (val) => controller.searchQuery.value = val,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate('search_student_name'),
                                        hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                                        prefixIcon: Icon(Remix.search_line, size: 16, color: _textSecondary),
                                        filled: true,
                                        fillColor: _scaffoldBg,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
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

                    // --- SECTION 3: LIST SISWA ---
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: Obx(() {
                        if (controller.isFetchingData.value || controller.isProcessingRecap.value) {
                          return const SliverToBoxAdapter(
                            child: Center(
                              child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
                            ),
                          );
                        }

                        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                        if (isCurrentSessionHoliday) {
                          return SliverToBoxAdapter(
                            child: Container(
                              margin: const EdgeInsets.only(top: 20),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                              decoration: BoxDecoration(
                                color: _colorPresent.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: _colorPresent.withOpacity(0.15)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Remix.emotion_laugh_line, size: 56, color: _colorPresent),
                                  const SizedBox(height: 16),
                                  Text(
                                    AppHelper.translate('today_is_free'),
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _colorPresent),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate('no_daily_attendance_for_holiday'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12, color: _textSecondary, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (controller.selectedClass.value == null) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(60.0),
                                child: Column(
                                  children: [
                                    Icon(Remix.stack_line, size: 40, color: _textSecondary.withOpacity(0.3)),
                                    const SizedBox(height: 16),
                                    Text(
                                      AppHelper.translate('select_class_filter'),
                                      style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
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
                                    Icon(Remix.inbox_archive_line, size: 40, color: _textSecondary.withOpacity(0.3)),
                                    const SizedBox(height: 12),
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
                              return _buildCompactStudentRow(entry.key, entry.value);
                            },
                            childCount: controller.filteredStudentDetails.length,
                          ),
                        );
                      }),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactStudentRow(String studentId, AttendanceStudentDetail detail) {
    Color statusColor = Colors.redAccent;
    IconData statusIcon = Remix.close_line;

    if (detail.finalStatus == 'present') {
      statusColor = _colorPresent;
      statusIcon = Remix.check_line;
    } else if (detail.finalStatus == 'late') {
      statusColor = _colorLate;
      statusIcon = Remix.time_line;
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
      statusIcon = Remix.skip_up_line;
    } else if (detail.finalStatus == 'permission') {
      statusColor = _colorPerm;
      statusIcon = Remix.information_line;
    } else if (detail.finalStatus == 'sick') {
      statusColor = _colorSick;
      statusIcon = Remix.capsule_line;
    }

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;
    final sortedSlots = detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(statusIcon, color: statusColor, size: 16),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        detail.name,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        AppHelper.translate(detail.finalStatus).toUpperCase(),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Remix.login_circle_line, size: 12, color: _textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      inTime,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: _textPrimary),
                    ),
                    const SizedBox(width: 12),
                    Icon(Remix.logout_circle_line, size: 12, color: _textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      outTime,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: _textPrimary),
                    ),
                  ],
                ),
                if (detail.notes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Text(
                      "📝 ${detail.notes}",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _colorPerm),
                    ),
                  ),
                if (sortedSlots.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sortedSlots.map((slotDetail) {
                        Color slotColor = _textSecondary;
                        IconData slotIcon = Remix.question_line;

                        if (slotDetail.status == 'present') {
                          slotColor = _colorPresent;
                          slotIcon = Remix.check_line;
                        } else if (slotDetail.status == 'absent') {
                          slotColor = _colorAbsent;
                          slotIcon = Remix.close_line;
                        } else if (slotDetail.status == 'permission' || slotDetail.status == 'sick') {
                          slotColor = _colorSick;
                          slotIcon = Remix.information_line;
                        }

                        final meta = controller.currentRecap.value?.slotMetadata[slotDetail.slotNumber.toString()];
                        final subjName = meta?.subjectName ?? '-';

                        return GestureDetector(
                          onTap: () => _showSlotDetailDialog(detail.name, slotDetail, meta, slotColor, slotIcon),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: slotColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: slotColor.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(slotIcon, size: 10, color: slotColor),
                                const SizedBox(width: 4),
                                Text(
                                  subjName,
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: slotColor),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isFinalized)
            IconButton(
              icon: Icon(Remix.edit_box_line, size: 18, color: _primarySoft),
              onPressed: () => _showEditStatusBottomSheet(studentId, detail),
            ),
        ],
      ),
    );
  }

  void _showSlotDetailDialog(String studentName, SlotAttendanceDetail slotDetail, ClassSlotMetadata? meta, Color color, IconData icon) {
    String statusText = AppHelper.translate('not_yet_attended');
    if (slotDetail.status == 'present')
      statusText = AppHelper.translate('present');
    else if (slotDetail.status == 'absent')
      statusText = AppHelper.translate('absent_without_reason');
    else if (slotDetail.status == 'permission')
      statusText = AppHelper.translate('permission');
    else if (slotDetail.status == 'sick')
      statusText = AppHelper.translate('sick');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              statusText.toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              "${AppHelper.translate('slot')} ${slotDetail.slotNumber} • ${meta?.timeRange ?? '-'}",
              style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 24),
            _buildDetailRow(Remix.book_open_line, AppHelper.translate('subject'), meta?.subjectName ?? '-'),
            const SizedBox(height: 12),
            _buildDetailRow(Remix.user_location_line, AppHelper.translate('teacher_in_charge'), meta?.teacherName ?? '-'),

            if (slotDetail.notes != null && slotDetail.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _colorSick.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _colorSick.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Remix.chat_quote_line, size: 14, color: _colorSick),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate('teacher_note'),
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: _colorSick),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(slotDetail.notes!, style: TextStyle(fontSize: 12, color: _textPrimary)),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),
            DynamicButton(
              onTap: () => Navigator.pop(ctx),
              backgroundColor: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(10),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              builder: (_) => Text(
                AppHelper.translate('close'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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
        Icon(icon, size: 16, color: _textSecondary),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 10, color: _textSecondary)),
            Text(
              value,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary),
            ),
          ],
        ),
      ],
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Remix.error_warning_line, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text(AppHelper.translate('delete_recap_question'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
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
              style: TextStyle(color: _textSecondary, fontWeight: FontWeight.bold),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteRecap();
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => Text(
              AppHelper.translate('delete_recap'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// --- DELEGATE UNTUK STICKY HEADER FILTER ---
class _StickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterDelegate({required this.child, required this.height});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          height: height,
          color: Theme.of(context).cardColor.withOpacity(0.9),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: Alignment.center,
          child: child,
        ),
      ),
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
