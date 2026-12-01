import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/subject_attendance_form_controller.dart';

class SubjectAttendanceFormScreen extends StatefulWidget {
  final ClassroomModel? classroom;
  final SubjectModel subject;
  final String teacherId;
  final SubjectAttendanceModel? attendance;

  /// Optional preloaded data dari Admin View untuk membuka form secara instan tanpa pembacaan ulang Firestore
  final List<UserModel>? initialStudents;
  final List<DayConfig>? initialDayConfigs;
  final List<ScheduleSlot>? initialTeacherSlots;
  final List<SubjectAttendanceModel>? existingSubjectAttendances;

  const SubjectAttendanceFormScreen({
    super.key,
    required this.classroom,
    this.attendance,
    required this.teacherId,
    required this.subject,
    this.initialStudents,
    this.initialDayConfigs,
    this.initialTeacherSlots,
    this.existingSubjectAttendances,
  });

  @override
  State<SubjectAttendanceFormScreen> createState() => _SubjectAttendanceFormScreenState();
}

class _SubjectAttendanceFormScreenState extends State<SubjectAttendanceFormScreen> {
  late SubjectAttendanceFormController controller;
  final TextEditingController _studentSearchController = TextEditingController();

  final double _cardRadius = 14.0;

  @override
  void initState() {
    super.initState();
    if (widget.classroom == null) return;
    controller = Get.put(
      SubjectAttendanceFormController(
        classroom: widget.classroom!,
        subject: widget.subject,
        attendance: widget.attendance,
        context: context,
        teacherId: widget.teacherId,
        initialStudents: widget.initialStudents,
        initialDayConfigs: widget.initialDayConfigs,
        initialTeacherSlots: widget.initialTeacherSlots,
        existingSubjectAttendances: widget.existingSubjectAttendances,
      ),
    );
    controller.initData();
  }

  @override
  void dispose() {
    _studentSearchController.dispose();
    if (Get.isRegistered<SubjectAttendanceFormController>()) {
      Get.delete<SubjectAttendanceFormController>();
    }
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => _isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFE2E8F0).withOpacity(0.75);
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.48);
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;
  Color get _surfaceBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);

  ({Color color, IconData icon, String shortLabel}) _getStatusConfig(
    String status,
  ) {
    switch (status) {
      case 'present':
        return (
          color: const Color(0xFF10B981),
          icon: Remix.checkbox_circle_line,
          shortLabel: AppHelper.translate('present'),
        );
      case 'absent':
        return (
          color: const Color(0xFFF43F5E),
          icon: Remix.close_circle_line,
          shortLabel: AppHelper.translate('absent'),
        );
      case 'permission':
        return (
          color: const Color(0xFF3B82F6),
          icon: Remix.mail_check_line,
          shortLabel: AppHelper.translate('permission'),
        );
      case 'sick':
        return (
          color: const Color(0xFFF59E0B),
          icon: Remix.heart_pulse_line,
          shortLabel: AppHelper.translate('sick'),
        );
      default:
        return (
          color: _isDark ? Colors.grey[700]! : Colors.grey[400]!,
          icon: Remix.indeterminate_circle_line,
          shortLabel: '-',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value && !controller.firstLoading.value,
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.75),
        progressIndicator: const LoadingAnimationWidget(),
        child: Scaffold(
          backgroundColor: _surfaceBg,
          appBar: _buildAppBar(context),
          body: controller.firstLoading.value ? const Center(child: LoadingAnimationWidget()) : _buildMainContent(context),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      title: Column(
        children: [
          Text(
            widget.attendance != null ? AppHelper.translate('edit_attendance') : AppHelper.translate('add_attendance'),
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            '${widget.classroom?.name ?? ""} • ${widget.subject.name ?? ""}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: _subtleText,
            ),
          ),
        ],
      ),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: _cardColor,
          child: IconButton(
            icon: Icon(
              EvaIcons.arrowBackOutline,
              color: Theme.of(context).colorScheme.onSurface,
              size: 18,
            ),
            onPressed: () => AppRoutes.goBack(context: context),
          ),
        ),
      ),
      actions: [
        if (controller.canEditAttendance.value)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: DynamicButton(
              isLoading: controller.saving.value,
              onTap: () => controller.saveAttendance(context),
              borderRadius: BorderRadius.circular(9),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              builder: (isHovered) => Row(
                children: [
                  const Icon(Symbols.save, size: 16, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate('save'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMainContent(BuildContext context) {
    if (controller.hasInvalidSlots.value) {
      return _buildErrorState(
        icon: Symbols.warning,
        color: Colors.red,
        message: AppHelper.translate('invalid_slots_detected'),
        action: TextButton.icon(
          onPressed: () => controller.deleteAttendance(context),
          icon: const Icon(Symbols.delete, color: Colors.red),
          label: Text(
            AppHelper.translate('delete_attendance'),
            style: const TextStyle(color: Colors.red),
          ),
        ),
      );
    }

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24 : 16,
            vertical: 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!controller.canEditAttendance.value)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Symbols.info, color: Colors.orange, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppHelper.translate(
                            controller.noSlotsScheduled.value
                                ? 'no_slots_scheduled'
                                : controller.slotsExhausted.value
                                ? 'slots_exhausted'
                                : 'you_have_no_active_slot_this_moment',
                          ),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w400,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // 1. Minimalist Session & Slot Selector
              _buildSessionDetailsCard(isDesktop),
              const SizedBox(height: 10),

              // 2. Clean Summary Ring & Quick Mark All
              _buildLiveSummaryAndBulkCard(isDesktop),
              const SizedBox(height: 12),

              // 3. Student Search & Filter Strip
              _buildStudentFilterAndSearchHeader(isDesktop),
              const SizedBox(height: 10),

              // 4. Minimalist Student List / Table
              if (isDesktop) _buildDesktopStudentTable() else _buildMobileStudentList(),

              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. MINIMALIST SESSION DETAILS & SLOT CHIPS
  // ===========================================================================
  Widget _buildSessionDetailsCard(bool isDesktop) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isDesktop ? 16 : 13),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop)
            Row(
              children: [
                Expanded(flex: 6, child: _buildInlineTitleField(theme)),
                const SizedBox(width: 10),
                Expanded(flex: 5, child: _buildInlineNoteField(theme)),
              ],
            )
          else ...[
            _buildInlineTitleField(theme),
            const SizedBox(height: 8),
            _buildInlineNoteField(theme),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: () => controller.selectDateTime(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                  decoration: BoxDecoration(
                    color: _surfaceBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _dividerColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.calendar_line, size: 13, color: _subtleText),
                      const SizedBox(width: 6),
                      Text(
                        controller.dateTime.value == null ? AppHelper.translate('not_set') : controller.timestampToString(controller.dateTime.value),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (controller.availableSlots.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    AppHelper.translate('no_slot_available'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: Colors.orange,
                    ),
                  ),
                )
              else
                ...controller.availableSlots.map((slot) {
                  final int slotNum = slot['slotNumber'] as int;
                  final timeRange = slot['timeRange'];
                  final bool isAvailable = slot['isAvailable'] as bool? ?? true;
                  final bool isSelected = controller.selectedSlotNumbers.contains(slotNum);

                  return InkWell(
                    onTap: () => controller.toggleSlotSelection(slotNum, isAvailable),
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6.5,
                      ),
                      decoration: BoxDecoration(
                        color: !isAvailable && !isSelected ? _surfaceBg.withOpacity(0.4) : (isSelected ? _primaryColor.withOpacity(0.10) : _surfaceBg),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? _primaryColor.withOpacity(0.55) : _dividerColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isAvailable && !isSelected) ...[
                            Icon(Remix.lock_line, size: 11.5, color: _subtleText),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            'Jam $slotNum (${timeRange.format(context)})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                              color: !isAvailable && !isSelected ? _subtleText : (isSelected ? _primaryColor : theme.colorScheme.onSurface.withOpacity(0.8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInlineTitleField(ThemeData theme) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.titleTX,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurface,
        ),
        decoration: InputDecoration(
          hintText: AppHelper.translate('enter_title'),
          hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
          prefixIcon: Icon(Remix.file_text_line, size: 14, color: _subtleText),
          filled: true,
          fillColor: _surfaceBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: _dividerColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: _dividerColor),
          ),
        ),
      ),
    );
  }

  Widget _buildInlineNoteField(ThemeData theme) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.attNoteTX,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: theme.colorScheme.onSurface,
        ),
        decoration: InputDecoration(
          hintText: '${AppHelper.translate('note')} (Opsional)',
          hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
          prefixIcon: Icon(Remix.sticky_note_line, size: 14, color: _subtleText),
          filled: true,
          fillColor: _surfaceBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: _dividerColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: _dividerColor),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. MINIMALIST SUMMARY RING & BULK ACTION CARD
  // ===========================================================================
  Widget _buildLiveSummaryAndBulkCard(bool isDesktop) {
    final theme = Theme.of(context);

    return Obx(() {
      final stats = controller.liveStats;
      final int p = stats['present'] ?? 0;
      final int a = stats['absent'] ?? 0;
      final int s = stats['sick'] ?? 0;
      final int perm = stats['permission'] ?? 0;
      final int total = controller.listStudent.length;
      final int rate = total > 0 ? ((p / total) * 100).round() : 0;

      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 16 : 13,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: _dividerColor),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(48, 48),
                    painter: _SubjectAttendanceRingPainter(
                      present: p,
                      sick: s,
                      perm: perm,
                      absent: a,
                      isDark: _isDark,
                    ),
                  ),
                  Text(
                    "$rate%",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tandai semua',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: _subtleText,
                        ),
                      ),
                      Text(
                        '$total siswa',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _subtleText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildBulkPill('${AppHelper.translate('present')} ($p)', 'present'),
                      _buildBulkPill('${AppHelper.translate('sick')} ($s)', 'sick'),
                      _buildBulkPill('${AppHelper.translate('permission')} ($perm)', 'permission'),
                      _buildBulkPill('${AppHelper.translate('absent')} ($a)', 'absent'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildBulkPill(String label, String id) {
    final config = _getStatusConfig(id);
    final isSelected = controller.bulkStatus.value == id;

    return InkWell(
      onTap: () {
        controller.bulkStatus.value = id;
        controller.changeStatusAll(id);
      },
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? config.color.withOpacity(0.08) : _surfaceBg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isSelected ? config.color.withOpacity(0.4) : _dividerColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: config.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? config.color : Theme.of(context).colorScheme.onSurface.withOpacity(0.75),
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. STUDENT SEARCH & FILTER HEADER
  // ===========================================================================
  Widget _buildStudentFilterAndSearchHeader(bool isDesktop) {
    final theme = Theme.of(context);

    return Obx(() {
      final stats = controller.liveStats;
      final int warnCount = stats['warning'] ?? 0;
      final String activeFilter = controller.studentStatusFilter.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 36,
            child: TextField(
              controller: _studentSearchController,
              onChanged: (v) => controller.studentSearchQuery.value = v,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                hintText: 'Cari nama siswa atau keterangan izin...',
                hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
                prefixIcon: Icon(Remix.search_line, size: 14, color: _subtleText),
                suffixIcon: controller.studentSearchQuery.value.isNotEmpty
                    ? IconButton(
                        icon: Icon(Remix.close_circle_fill, size: 14, color: _subtleText),
                        onPressed: () {
                          _studentSearchController.clear();
                          controller.studentSearchQuery.value = '';
                        },
                      )
                    : null,
                filled: true,
                fillColor: _cardColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: BorderSide(color: _dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: BorderSide(color: _dividerColor),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterTabChip(
                  'all',
                  'Semua (${controller.listStudent.length})',
                  activeFilter == 'all',
                ),
                if (warnCount > 0) ...[
                  const SizedBox(width: 6),
                  _buildFilterTabChip(
                    'warning',
                    'Izin / Info ($warnCount)',
                    activeFilter == 'warning',
                    accentColor: const Color(0xFF3B82F6),
                  ),
                ],
                const SizedBox(width: 6),
                _buildFilterTabChip(
                  'present',
                  'Hadir (${stats['present'] ?? 0})',
                  activeFilter == 'present',
                ),
                const SizedBox(width: 6),
                _buildFilterTabChip(
                  'permission',
                  'Izin (${stats['permission'] ?? 0})',
                  activeFilter == 'permission',
                ),
                const SizedBox(width: 6),
                _buildFilterTabChip(
                  'sick',
                  'Sakit (${stats['sick'] ?? 0})',
                  activeFilter == 'sick',
                ),
                const SizedBox(width: 6),
                _buildFilterTabChip(
                  'absent',
                  'Alpa (${stats['absent'] ?? 0})',
                  activeFilter == 'absent',
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildFilterTabChip(
    String key,
    String label,
    bool isSelected, {
    Color? accentColor,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: () => controller.studentStatusFilter.value = key,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? (accentColor != null ? accentColor.withOpacity(0.10) : onSurface.withOpacity(0.08)) : _cardColor,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isSelected ? (accentColor ?? onSurface.withOpacity(0.35)) : _dividerColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? (accentColor ?? onSurface) : (accentColor?.withOpacity(0.85) ?? _subtleText),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TEKS KECIL ITALIC BERWARNA (fontSize: 9, fontStyle: FontStyle.italic)
  // DAPAT DI-TAP UNTUK MEMBUKA MODAL DETAIL PERIZINAN FORMAL
  // ===========================================================================
  Widget _buildSubtleColoredPermissionText({
    required UserModel student,
    required Map<String, String> attData,
  }) {
    final bool needsWarning = attData['needs_warning'] == 'true';
    final String warningReason = attData['warning_reason'] ?? '';
    final String note = attData['note'] ?? '';
    final String systemStatus = attData['system_status'] ?? 'present';

    if (!needsWarning && note.isEmpty) {
      return const SizedBox.shrink();
    }

    Color textColor;
    if (needsWarning) {
      if (systemStatus == 'sick') {
        textColor = _isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706); // Amber lembut
      } else if (systemStatus == 'absent') {
        textColor = _isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48); // Rose lembut
      } else if (systemStatus == 'conflict') {
        textColor = _isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED); // Violet lembut
      } else {
        textColor = _isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB); // Biru untuk Izin / Dispensasi
      }
    } else {
      textColor = _primaryColor.withOpacity(0.85);
    }

    final bool hasDistinctNote = note.isNotEmpty && (!needsWarning || note.trim().toLowerCase() != warningReason.trim().toLowerCase());

    final String displayLine = [
      if (needsWarning && warningReason.isNotEmpty) warningReason,
      if (hasDistinctNote) note,
    ].join(' — ');

    if (displayLine.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: GestureDetector(
        onTap: () => _showPermissionDetailModal(student, attData),
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                displayLine,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 9,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w400,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Remix.information_line,
              size: 10.5,
              color: textColor.withOpacity(0.85),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. MINIMALIST MOBILE & DESKTOP STUDENT LIST (CLEAN & LOW-NOISE)
  // ===========================================================================
  Widget _buildMobileStudentList() {
    final students = controller.filteredStudents;
    if (students.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text(
            'Tidak ada siswa pada kategori ini.',
            style: TextStyle(fontSize: 12, color: _subtleText),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _dividerColor),
      ),
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: students.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: _dividerColor),
        itemBuilder: (context, index) {
          final student = students[index];
          return Obx(() {
            final attData = controller.studentAttendanceStatus[student.id] ?? const {};
            final currentStatus = attData['status'] ?? 'not_set';
            final String note = attData['note'] ?? '';
            final bool hasNote = note.isNotEmpty;
            final bool needsWarning = attData['needs_warning'] == 'true';
            final String? validImage = (student.image != null && student.image!.trim().isNotEmpty) ? student.image : null;

            return Padding(
              key: ValueKey('form_mobile_row_${student.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ImageWidget(
                        width: 30,
                        height: 30,
                        borderRadius: 8,
                        imageUrl: validImage,
                        initial: AppHelper.getInitials(student.name),
                        bgColor: _surfaceBg,
                        initialFontSize: 10.5,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name ?? AppHelper.translate('unknown'),
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12.5,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            _buildSubtleColoredPermissionText(
                              student: student,
                              attData: attData,
                            ),
                          ],
                        ),
                      ),
                      if (needsWarning)
                        IconButton(
                          tooltip: 'Detail Perizinan',
                          onPressed: () => _showPermissionDetailModal(student, attData),
                          icon: const Icon(
                            Remix.file_info_line,
                            size: 15,
                          ),
                          color: const Color(0xFF3B82F6),
                          visualDensity: VisualDensity.compact,
                        ),
                      IconButton(
                        tooltip: 'Catatan Guru Mapel',
                        onPressed: () => _editStudentNote(student),
                        icon: Icon(
                          hasNote ? Remix.chat_3_fill : Remix.chat_3_line,
                          size: 15,
                        ),
                        color: hasNote ? _primaryColor : _subtleText,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSegmentedStatusPill('present', currentStatus, student.id!),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildSegmentedStatusPill('sick', currentStatus, student.id!),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildSegmentedStatusPill('permission', currentStatus, student.id!),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildSegmentedStatusPill('absent', currentStatus, student.id!),
                      ),
                    ],
                  ),
                ],
              ),
            );
          });
        },
      ),
    );
  }

  Widget _buildDesktopStudentTable() {
    final students = controller.filteredStudents;
    if (students.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: _dividerColor),
        ),
        child: Center(
          child: Text(
            'Tidak ada siswa pada kategori ini.',
            style: TextStyle(fontSize: 12, color: _subtleText),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _dividerColor),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: _surfaceBg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(_cardRadius)),
              border: Border(bottom: BorderSide(color: _dividerColor)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: Text(
                    '#',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: _subtleText,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    "Siswa",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: _subtleText,
                    ),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Text(
                    'Kehadiran',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: _subtleText,
                    ),
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Center(
                    child: Text(
                      "Info / Catatan",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: _subtleText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: students.length,
            separatorBuilder: (context, index) => Divider(height: 1, color: _dividerColor),
            itemBuilder: (context, index) {
              final student = students[index];
              return Obx(() {
                final attData = controller.studentAttendanceStatus[student.id] ?? const {};
                final currentStatus = attData['status'] ?? 'not_set';
                final String note = attData['note'] ?? '';
                final bool hasNote = note.isNotEmpty;
                final bool needsWarning = attData['needs_warning'] == 'true';
                final String? validImage = (student.image != null && student.image!.trim().isNotEmpty) ? student.image : null;

                return Padding(
                  key: ValueKey('form_desktop_row_${student.id}'),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          "${index + 1}",
                          style: TextStyle(
                            color: _subtleText,
                            fontWeight: FontWeight.w400,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            ImageWidget(
                              width: 28,
                              height: 28,
                              borderRadius: 7,
                              imageUrl: validImage,
                              initial: AppHelper.getInitials(student.name),
                              bgColor: _surfaceBg,
                              initialFontSize: 10,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    student.name ?? AppHelper.translate('unknown'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12.5,
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                  ),
                                  _buildSubtleColoredPermissionText(
                                    student: student,
                                    attData: attData,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 5,
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildSegmentedStatusPill('present', currentStatus, student.id!),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildSegmentedStatusPill('sick', currentStatus, student.id!),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildSegmentedStatusPill('permission', currentStatus, student.id!),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildSegmentedStatusPill('absent', currentStatus, student.id!),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (needsWarning)
                              IconButton(
                                tooltip: 'Detail Perizinan',
                                onPressed: () => _showPermissionDetailModal(student, attData),
                                icon: const Icon(
                                  Remix.file_info_line,
                                  size: 15,
                                  color: Color(0xFF3B82F6),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            IconButton(
                              tooltip: 'Catatan Guru Mapel',
                              onPressed: () => _editStudentNote(student),
                              icon: Icon(
                                hasNote ? Remix.chat_3_fill : Remix.chat_3_line,
                                size: 15,
                                color: hasNote ? _primaryColor : _subtleText,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedStatusPill(
    String statusId,
    String currentStatus,
    String studentId,
  ) {
    final config = _getStatusConfig(statusId);
    final bool isSelected = currentStatus == statusId;

    return InkWell(
      onTap: () => controller.changeAttendanceStatus(studentId, statusId),
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected ? config.color.withOpacity(0.09) : _surfaceBg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isSelected ? config.color.withOpacity(0.45) : _dividerColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isSelected) ...[
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: config.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                config.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                  color: isSelected ? config.color : Theme.of(context).colorScheme.onSurface.withOpacity(0.65),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState({
    required IconData icon,
    required Color color,
    required String message,
    Widget? action,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: color),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: TextStyle(color: _subtleText, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: 16), action],
        ],
      ),
    );
  }

  // ===========================================================================
  // MODAL DETAIL PERIZINAN FORMAL (MENAMPILKAN GURU/PETUGAS PENCATAT & RINCIAN)
  // ===========================================================================
  void _showPermissionDetailModal(
    UserModel student,
    Map<String, String> attData,
  ) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final DateTime targetDate = (controller.dateTime.value ?? Timestamp.now()).toDate();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: isDesktop ? 500 : double.infinity),
      builder: (ctx) => _StudentPermissionDetailSheet(
        student: student,
        classroomName: widget.classroom?.name ?? '-',
        targetDate: targetDate,
        attData: attData,
        controller: controller,
        onEditTeacherNote: () {
          Navigator.pop(ctx);
          _editStudentNote(student);
        },
      ),
    );
  }

  void _editStudentNote(UserModel student) {
    controller.singleNoteTX.text = controller.studentAttendanceStatus[student.id]?['note'] ?? '';
    AppModal.show(
      context: context,
      builder: (dialogContext) => controller.inputSheet(
        title: '${AppHelper.translate('note')} • ${student.name ?? ""}',
        controller: controller.singleNoteTX,
        onSubmit: () {
          controller.changeAttendanceNotes(context, student.id, controller.singleNoteTX.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }
}

// =============================================================================
// BOTTOM SHEET: FORMAL PERMISSION DETAIL FOR TEACHERS
// =============================================================================
class _StudentPermissionDetailSheet extends StatefulWidget {
  final UserModel student;
  final String classroomName;
  final DateTime targetDate;
  final Map<String, String> attData;
  final SubjectAttendanceFormController controller;
  final VoidCallback onEditTeacherNote;

  const _StudentPermissionDetailSheet({
    required this.student,
    required this.classroomName,
    required this.targetDate,
    required this.attData,
    required this.controller,
    required this.onEditTeacherNote,
  });

  @override
  State<_StudentPermissionDetailSheet> createState() => _StudentPermissionDetailSheetState();
}

class _StudentPermissionDetailSheetState extends State<_StudentPermissionDetailSheet> {
  bool _isLoadingDocs = true;
  List<StudentPermissionModel> _activePermissions = [];

  @override
  void initState() {
    super.initState();
    _loadStudentPermissionDocs();
  }

  Future<void> _loadStudentPermissionDocs() async {
    // 1. Gunakan cache yang sudah diambil oleh SubjectAttendanceFormController (0ms, 0 Firestore reads!)
    if (widget.controller.hasPermissionCacheForCurrentDate) {
      _activePermissions = widget.controller.getCachedPermissionsForStudent(widget.student.id);
      _isLoadingDocs = false;
      return;
    }

    // 2. Fallback ke jaringan hanya jika cache belum tersedia
    try {
      final d = widget.targetDate;
      final dateOnly = DateTime(d.year, d.month, d.day);
      final startOfDay = Timestamp.fromDate(dateOnly);

      final snap = await widget.controller.firestoreRefs.studentPermissionRef.where('classroom_id', isEqualTo: widget.controller.classroom.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();

      final List<StudentPermissionModel> matched = [];
      for (final doc in snap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.studentId == widget.student.id && perm.appliesToDate(dateOnly)) {
          matched.add(perm);
        }
      }
      if (!mounted) return;
      setState(() {
        _activePermissions = matched;
        _isLoadingDocs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingDocs = false);
    }
  }

  String _formatDateSpan(StudentPermissionModel perm) {
    final s = perm.startDate.toDate();
    final e = perm.endDate.toDate();
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return DateFormat('dd MMM yyyy').format(s);
    }
    return '${DateFormat('dd MMM yyyy').format(s)} – ${DateFormat('dd MMM yyyy').format(e)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final surfaceBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final borderColor = isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.52);

    final String warningReason = widget.attData['warning_reason'] ?? '';
    final String teacherNote = widget.attData['note'] ?? '';
    final String? validImage = (widget.student.image != null && widget.student.image!.trim().isNotEmpty) ? widget.student.image : null;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 34,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: theme.dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),

            // Header: Student Info + Close Button
            Row(
              children: [
                ImageWidget(
                  width: 36,
                  height: 36,
                  borderRadius: 9,
                  imageUrl: validImage,
                  initial: AppHelper.getInitials(widget.student.name),
                  bgColor: surfaceBg,
                  initialFontSize: 12,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.student.name ?? '-',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Kelas ${widget.classroomName} • Detail Perizinan & Keterangan',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(
                      Remix.close_line,
                      size: 16,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 14),

            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: _isLoadingDocs
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: LoadingAnimationWidget()),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_activePermissions.isNotEmpty)
                            ..._activePermissions.map((perm) {
                              final sortedSlots = perm.slotNumbers.toList()..sort();
                              final String issuer = perm.issuerName.trim().isNotEmpty ? perm.issuerName : 'Petugas / Guru Piket';
                              final String createdStr = DateFormat('dd MMM yyyy, HH:mm').format(perm.createdAt.toDate());

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: surfaceBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Top Row: Category Badge & Date Range
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF3B82F6).withOpacity(0.10),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            perm.categoryLabel,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w500,
                                              color: Color(0xFF3B82F6),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _formatDateSpan(perm),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Formal Officer / Teacher Issuer Box
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Remix.shield_user_line,
                                            size: 16,
                                            color: theme.primaryColor,
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Dicatat oleh Guru / Petugas',
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w400,
                                                    color: textSecondary,
                                                  ),
                                                ),
                                                const SizedBox(height: 1),
                                                Text(
                                                  issuer,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w500,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            createdStr,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w400,
                                              color: textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 11),

                                    // Scope (Full Day vs Per Slot)
                                    _buildDetailInfoRow(
                                      label: 'Cakupan Jam',
                                      value: perm.isFullDay ? 'Sehari Penuh (Semua Jam Pelajaran)' : 'Jam Pelajaran ke-${sortedSlots.join(", ")}',
                                      textPrimary: textPrimary,
                                      textSecondary: textSecondary,
                                    ),
                                    const SizedBox(height: 8),

                                    // Reason / Alasan
                                    _buildDetailInfoRow(
                                      label: 'Keterangan / Alasan Izin',
                                      value: perm.reason.isNotEmpty ? perm.reason : '-',
                                      textPrimary: textPrimary,
                                      textSecondary: textSecondary,
                                    ),

                                    // Per-slot breakdown if not full day
                                    if (!perm.isFullDay && perm.slotDetails.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        'Rincian Per Jam Pelajaran',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w400,
                                          color: textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: sortedSlots.map((sn) {
                                          final sd = perm.slotDetails[sn.toString()];
                                          final st = sd?.status ?? perm.attendanceStatus;
                                          final stLabel = AppHelper.translate(st);
                                          final subj = (sd?.subjectName != null && sd!.subjectName!.isNotEmpty) ? ' • ${sd.subjectName}' : '';
                                          final slotNote = (sd?.note != null && sd!.note!.trim().isNotEmpty && sd.note != perm.reason) ? ' (${sd.note})' : '';
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cardBg,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: borderColor),
                                            ),
                                            child: Text(
                                              'Jam $sn: $stLabel$subj$slotNote',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w400,
                                                color: textPrimary,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],

                                    // Attachment or Signature preview if available
                                    if ((perm.attachment != null && perm.attachment!.isNotEmpty) || (perm.signature != null && perm.signature!.isNotEmpty)) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          if (perm.attachment != null && perm.attachment!.isNotEmpty)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Lampiran Bukti',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  ClipRRect(
                                                    borderRadius: BorderRadius.circular(8),
                                                    child: Image.network(
                                                      perm.attachment!,
                                                      height: 70,
                                                      width: double.infinity,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, __, ___) => const SizedBox(),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (perm.attachment != null && perm.attachment!.isNotEmpty && perm.signature != null && perm.signature!.isNotEmpty) const SizedBox(width: 10),
                                          if (perm.signature != null && perm.signature!.isNotEmpty)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Tanda Tangan',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Container(
                                                    height: 70,
                                                    width: double.infinity,
                                                    padding: const EdgeInsets.all(4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(color: borderColor),
                                                    ),
                                                    child: Image.network(
                                                      perm.signature!,
                                                      fit: BoxFit.contain,
                                                      errorBuilder: (_, __, ___) => const SizedBox(),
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
                              );
                            })
                          else ...[
                            // Fallback jika info berasal dari mesin absensi / catatan guru
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: surfaceBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (warningReason.isNotEmpty) ...[
                                    _buildDetailInfoRow(
                                      label: 'Informasi Sistem / Mesin Absensi',
                                      value: warningReason,
                                      textPrimary: textPrimary,
                                      textSecondary: textSecondary,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  _buildDetailInfoRow(
                                    label: 'Catatan Guru Mata Pelajaran',
                                    value: teacherNote.isNotEmpty ? teacherNote : 'Belum ada catatan khusus.',
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                  ),
                                ],
                              ),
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
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: borderColor),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Tutup',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: widget.onEditTeacherNote,
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.primaryColor,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Catatan Mapel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailInfoRow({
    required String label,
    required String value,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: textPrimary,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CUSTOM PAINTER: MINIMALIST RADIAL ATTENDANCE PROGRESS RING
// =============================================================================
class _SubjectAttendanceRingPainter extends CustomPainter {
  final int present;
  final int sick;
  final int perm;
  final int absent;
  final bool isDark;

  _SubjectAttendanceRingPainter({
    required this.present,
    required this.sick,
    required this.perm,
    required this.absent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 4.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = present + sick + perm + absent;
    final Paint bgPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);
    if (total <= 0) return;

    final segments = [
      (present, const Color(0xFF10B981)),
      (perm, const Color(0xFF3B82F6)),
      (sick, const Color(0xFFF59E0B)),
      (absent, const Color(0xFFF43F5E)),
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
  bool shouldRepaint(covariant _SubjectAttendanceRingPainter oldDelegate) {
    return oldDelegate.present != present || oldDelegate.sick != sick || oldDelegate.perm != perm || oldDelegate.absent != absent || oldDelegate.isDark != isDark;
  }
}
