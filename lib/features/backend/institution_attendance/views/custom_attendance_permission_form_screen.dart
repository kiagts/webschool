import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_permission_form_controller.dart';

/// Layar Form & Manajemen Perizinan Khusus Custom Attendance
/// (`CustomAttendancePermissionFormScreen`).
///
/// Menyimpan data perizinan ke subcollection:
/// `school/{schoolId}/custom_attendances/{sessionId}/permissions`
/// Dilengkapi dengan **Statistik Perizinan & Statistik Bentuk Izin** untuk sesi & kelas terpilih.
class CustomAttendancePermissionFormScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final CustomAttendancePermissionModel? existingPermission;

  const CustomAttendancePermissionFormScreen({
    super.key,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPermission,
  });

  @override
  State<CustomAttendancePermissionFormScreen> createState() => _CustomAttendancePermissionFormScreenState();
}

class _CustomAttendancePermissionFormScreenState extends State<CustomAttendancePermissionFormScreen> {
  late CustomAttendancePermissionFormController controller;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CustomAttendancePermissionFormController(
        context: context,
        initialSession: widget.initialSession,
        initialClassId: widget.initialClassId,
        initialDate: widget.initialDate,
        preselectedStudentId: widget.preselectedStudentId,
        existingPermission: widget.existingPermission,
      ),
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<CustomAttendancePermissionFormController>()) {
      Get.delete<CustomAttendancePermissionFormController>();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initial = isEndDate ? controller.endDate.value : controller.startDate.value;
    final firstDate = isEndDate ? controller.startDate.value : DateTime.now().subtract(const Duration(days: 60));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime.now().add(const Duration(days: 120)),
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
        controller.setEndDate(picked);
      } else {
        controller.setStartDate(picked);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isEdit = widget.existingPermission != null;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = Theme.of(context).cardColor;
    final Color scaffoldBg = isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final Color inputBg = isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSub = isDark ? Colors.white60 : const Color(0xFF64748B);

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
          onPressed: () => Navigator.pop(context, true),
        ),
        title: Obx(() {
          final isPrayer = controller.isPrayerOrMenstruationEnabled;
          return Text(
            isEdit ? AppHelper.translate('edit_activity_permission_title') : (isPrayer ? AppHelper.translate('activity_and_menstruation_permission_form_title') : AppHelper.translate('custom_activity_permission_form_title')),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          );
        }),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(isDesktop ? 28 : 20).copyWith(
                    bottom: MediaQuery.of(context).padding.bottom + 36,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── 1. Pilih Sesi Kegiatan Custom Attendance & Kelas ────────
                      _buildSessionAndClassSection(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),
                      Divider(color: borderColor, height: 1),
                      const SizedBox(height: 18),

                      // ── 2. Pilih Bentuk Perizinan (Haid, Izin, Dispensasi, Sakit) ──
                      _buildPermissionTypeSelector(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),

                      // ── 3. Durasi & Rentang Tanggal Izin ───────────────────────
                      _buildDurationAndDateSection(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),

                      // ── 4. Pilih Siswa (Bisa 1 atau Banyak Siswa Sekaligus) ────
                      _buildStudentSelectorSection(
                        cardBg: cardBg,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                        isEdit: isEdit,
                      ),
                      const SizedBox(height: 16),

                      // ── 5. Keterangan / Alasan Perizinan ──────────────────────
                      Text(
                        AppHelper.translate('permission_reason_or_note_label'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSub,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: controller.reasonController,
                        maxLines: 2,
                        style: AppDecoration.inputTextStyle(context),
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate('permission_reason_hint'),
                          borderRadius: 10,
                          bgColor: inputBg,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // ── Tombol Simpan Perizinan ───────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: Obx(() {
                          final isHaid = controller.selectedPermissionType.value == 'menstruation';
                          final btnColor = isHaid ? _colorMenstruation : _primarySoft;
                          final count = controller.selectedStudentIds.length;

                          return DynamicButton(
                            onTap: controller.isSaving.value
                                ? null
                                : () async {
                                    final ok = await controller.savePermission();
                                    if (ok && isEdit && context.mounted) {
                                      Navigator.pop(context, true);
                                    }
                                  },
                            backgroundColor: btnColor,
                            hoverColor: btnColor.withOpacity(0.88),
                            borderRadius: BorderRadius.circular(10),
                            isLoading: controller.isSaving.value,
                            builder: (_) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isHaid ? Remix.heart_pulse_line : Remix.check_line,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  isEdit
                                      ? AppHelper.translate('update_permission_data_btn')
                                      : (count > 0
                                            ? AppHelper.translate(
                                                'save_permission_for_n_students_btn',
                                                args: [count.toString()],
                                              )
                                            : AppHelper.translate('save_activity_permission_btn')),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),

                      // ── 6. Statistik & Daftar Perizinan Aktif pada Sesi & Kelas Ini ───
                      if (!isEdit) ...[
                        const SizedBox(height: 28),
                        Divider(color: borderColor, height: 1),
                        const SizedBox(height: 20),
                        _buildPermissionStatisticsCard(
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                        ),
                        const SizedBox(height: 18),
                        _buildExistingPermissionsListSection(
                          cardBg: cardBg,
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                        ),
                      ],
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

  Widget _buildSessionAndClassSection({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final bool lockSession = widget.initialSession != null || widget.existingPermission != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('custom_attendance_activity_label'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(() {
          final currentSession = controller.selectedSession.value;
          if (lockSession && currentSession != null) {
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _primarySoft.withOpacity(0.28)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      currentSession.category == 'prayer' ? Remix.sparkling_line : Remix.calendar_check_line,
                      size: 16,
                      color: _primarySoft,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentSession.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${currentSession.formattedScheduleLabel} • ${currentSession.startTime} - ${currentSession.endTime}",
                          style: TextStyle(fontSize: 11, color: textSub),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currentSession.scheduleTypeBadgeLabel,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<CustomAttendanceSessionModel>(
                value: currentSession,
                isExpanded: true,
                icon: Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
                items: controller.allSessions.map((s) {
                  return DropdownMenuItem(
                    value: s,
                    child: Text(
                      "${s.title} (${s.startTime}-${s.endTime})",
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) controller.changeSession(val);
                },
              ),
            ),
          );
        }),
        const SizedBox(height: 14),

        // Pilihan Kelas
        Text(
          AppHelper.translate('select_class'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(() {
          final classes = controller.availableClasses;
          if (classes.isEmpty) {
            return Text(
              AppHelper.translate("no_classes_available"),
              style: TextStyle(fontSize: 11.5, color: textSub),
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: classes.map((ClassroomModel cls) {
                final isSelected = controller.selectedClass.value?.id == cls.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => controller.changeClass(cls),
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSelected ? textMain : inputBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? textMain : borderColor,
                        ),
                      ),
                      child: Text(
                        cls.name ?? '-',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Theme.of(context).cardColor : textSub,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPermissionTypeSelector({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final isPrayer = controller.isPrayerOrMenstruationEnabled;
      final currentType = controller.selectedPermissionType.value;

      final types = [
        if (isPrayer)
          (
            id: 'menstruation',
            title: AppHelper.translate('menstruation_leave_option_title'),
            subtitle: AppHelper.translate('menstruation_leave_option_desc'),
            icon: Remix.heart_pulse_line,
            color: _colorMenstruation,
          ),
        (
          id: 'permission',
          title: AppHelper.translate('activity_permission'),
          subtitle: AppHelper.translate('activity_permission_option_desc'),
          icon: Remix.mail_check_line,
          color: _colorPerm,
        ),
        (
          id: 'dispensation',
          title: AppHelper.translate('dispensation_or_duty_title'),
          subtitle: AppHelper.translate('dispensation_or_duty_desc'),
          icon: Remix.award_line,
          color: _colorDispensation,
        ),
        (
          id: 'sick',
          title: AppHelper.translate('sick'),
          subtitle: AppHelper.translate('sick_option_desc'),
          icon: Remix.hospital_line,
          color: _colorSick,
        ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('permission_form_type_label'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textSub,
            ),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: types.length,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              mainAxisExtent: 64,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (_, idx) {
              final item = types[idx];
              final selected = currentType == item.id;
              return InkWell(
                onTap: () => controller.setPermissionType(item.id),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? item.color.withOpacity(0.10) : inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? item.color.withOpacity(0.55) : borderColor,
                      width: selected ? 1.3 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: item.color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(item.icon, size: 16, color: item.color),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? item.color : textMain,
                              ),
                            ),
                            Text(
                              item.subtitle,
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
            },
          ),
        ],
      );
    });
  }

  Widget _buildDurationAndDateSection({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final isHaid = controller.selectedPermissionType.value == 'menstruation';
      final accent = isHaid ? _colorMenstruation : _primarySoft;
      final maxDays = controller.defaultMaxMenstruationDays;
      final curDays = controller.selectedDurationDays;
      final presetDays = {1, 3, 5, maxDays}.toList()..sort();

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withOpacity(0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withOpacity(0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Remix.calendar_event_line, size: 15, color: accent),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    isHaid ? AppHelper.translate('menstruation_duration_and_date_range_title') : AppHelper.translate('permission_duration_and_date_range_title'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "$curDays ${AppHelper.translate('days_label')}",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('multi_day_permission_auto_apply_desc'),
              style: TextStyle(fontSize: 10.5, color: textSub),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: presetDays.map((d) {
                final selected = curDays == d;
                return InkWell(
                  onTap: () => controller.applyDurationPreset(d),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? accent : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: selected ? accent : borderColor),
                    ),
                    child: Text(
                      d == 1 ? AppHelper.translate('one_day_today_only') : "$d ${AppHelper.translate('days_label')}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : textMain,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildDateTrigger(
                    label: AppHelper.translate('start_date'),
                    date: controller.startDate.value,
                    onTap: () => _pickDate(isEndDate: false),
                    inputBg: Theme.of(context).cardColor,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDateTrigger(
                    label: AppHelper.translate('end_date'),
                    date: controller.endDate.value,
                    onTap: () => _pickDate(isEndDate: true),
                    inputBg: Theme.of(context).cardColor,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildDateTrigger({
    required String label,
    required DateTime date,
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
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: textSub),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat('dd MMM yyyy').format(date),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
                Icon(Remix.calendar_line, size: 14, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentSelectorSection({
    required Color cardBg,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    required bool isEdit,
  }) {
    return Obx(() {
      final isHaid = controller.selectedPermissionType.value == 'menstruation';
      final accent = isHaid ? _colorMenstruation : _primarySoft;
      final selectedCount = controller.selectedStudentIds.length;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEdit
                    ? AppHelper.translate('student_given_permission_label')
                    : AppHelper.translate(
                        'select_students_n_selected',
                        args: [selectedCount.toString()],
                      ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textSub,
                ),
              ),
              if (!isEdit)
                Row(
                  children: [
                    InkWell(
                      onTap: controller.selectAllFilteredStudents,
                      child: Text(
                        AppHelper.translate('select_all'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: controller.clearSelectedStudents,
                      child: Text(
                        AppHelper.translate('reset'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textSub,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (!isEdit) ...[
            SizedBox(
              height: 38,
              child: TextField(
                controller: controller.studentSearchController,
                onChanged: controller.searchStudents,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: AppHelper.translate('search_student_name'),
                  hintStyle: TextStyle(fontSize: 11.5, color: textSub),
                  prefixIcon: Icon(Remix.search_line, size: 15, color: textSub),
                  filled: true,
                  fillColor: inputBg,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          Container(
            constraints: const BoxConstraints(maxHeight: 230),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: controller.isFetchingStudents.value
                ? const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: LoadingAnimationWidget()),
                  )
                : controller.filteredStudents.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Center(
                      child: Text(
                        AppHelper.translate('no_data_found'),
                        style: TextStyle(fontSize: 12, color: textSub),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    itemCount: controller.filteredStudents.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (_, idx) {
                      final st = controller.filteredStudents[idx];
                      final uid = st.userId ?? '';
                      return Obx(() {
                        final isSelected = controller.selectedStudentIds.contains(uid);
                        final existingActive = controller.sessionPermissions.firstWhereOrNull(
                          (p) => p.studentId == uid && p.appliesToDate(controller.startDate.value),
                        );

                        return InkWell(
                          onTap: () => controller.toggleStudentSelection(st),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                  size: 17,
                                  color: isSelected ? accent : textSub,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    st.name ?? '-',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: textMain,
                                    ),
                                  ),
                                ),
                                if (existingActive != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (existingActive.isMenstruation ? _colorMenstruation : _colorPerm).withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      existingActive.permissionTypeLabel,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: existingActive.isMenstruation ? _colorMenstruation : _colorPerm,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      });
                    },
                  ),
          ),
        ],
      );
    });
  }

  /// Kartu Statistik Perizinan & Statistik Bentuk Izin untuk Sesi & Kelas terpilih
  Widget _buildPermissionStatisticsCard({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final total = controller.totalRecordedPermissionsCount;
      final activeToday = controller.activeOnReferenceDateCount;
      final haid = controller.menstruationPermissionsCount;
      final disp = controller.dispensationPermissionsCount;
      final perm = controller.activityPermitCount;
      final sick = controller.sickPermissionsCount;
      final isPrayer = controller.isPrayerOrMenstruationEnabled;

      final items = [
        if (isPrayer || haid > 0)
          (
            label: AppHelper.translate('menstruation_leave'),
            count: haid,
            color: _colorMenstruation,
            icon: Remix.heart_pulse_line,
          ),
        (
          label: AppHelper.translate('dispensation'),
          count: disp,
          color: _colorDispensation,
          icon: Remix.award_line,
        ),
        (
          label: AppHelper.translate('activity_permission'),
          count: perm,
          color: _colorPerm,
          icon: Remix.mail_check_line,
        ),
        (
          label: AppHelper.translate('sick'),
          count: sick,
          color: _colorSick,
          icon: Remix.hospital_line,
        ),
      ];

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: inputBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Remix.pie_chart_2_line, size: 16, color: _primarySoft),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    AppHelper.translate('permission_and_form_statistics_title'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "${AppHelper.translate('active_on_this_date')}: $activeToday • ${AppHelper.translate('total')}: $total",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _primarySoft,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (total > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 7,
                  child: Row(
                    children: items.where((e) => e.count > 0).map((e) {
                      return Expanded(
                        flex: e.count,
                        child: Container(color: e.color),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((item) {
                final pct = total > 0 ? ((item.count / total) * 100).round() : 0;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: item.color.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: item.color.withOpacity(0.28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 13, color: item.color),
                      const SizedBox(width: 6),
                      Text(
                        "${item.label}: ${item.count}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                      if (total > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          "($pct%)",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: item.color,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildExistingPermissionsListSection({
    required Color cardBg,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final list = controller.filteredSessionPermissions;
      final filter = controller.permissionFilterType.value;
      final refDate = widget.initialDate ?? DateTime.now();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.file_list_3_line, size: 16, color: _primarySoft),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  "${AppHelper.translate('recorded_permissions_in_activity_title')} (${list.length})",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textMain,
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
              children:
                  [
                    ('all', AppHelper.translate('all')),
                    ('active_today', AppHelper.translate('active_on_this_date')),
                    ('menstruation', AppHelper.translate('menstruation_leave')),
                    ('dispensation', AppHelper.translate('dispensation')),
                    ('permission', AppHelper.translate('activity_permission')),
                    ('sick', AppHelper.translate('sick')),
                  ].map((item) {
                    final active = filter == item.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => controller.permissionFilterType.value = item.$1,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                          decoration: BoxDecoration(
                            color: active ? textMain : inputBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: active ? textMain : borderColor),
                          ),
                          child: Text(
                            item.$2,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? cardBg : textSub,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          if (controller.isFetchingPermissions.value)
            const Padding(
              padding: EdgeInsets.all(20.0),
              child: Center(child: LoadingAnimationWidget()),
            )
          else if (list.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Center(
                child: Text(
                  AppHelper.translate('no_permission_records_in_category'),
                  style: TextStyle(fontSize: 11.5, color: textSub),
                ),
              ),
            )
          else
            ...list.map((perm) {
              final color = perm.isMenstruation ? _colorMenstruation : (perm.isDispensation ? _colorDispensation : (perm.isSick ? _colorSick : _colorPerm));
              final isActiveOnRef = perm.appliesToDate(refDate);
              final days = perm.totalDurationDays;
              final dayIdx = perm.dayNumberOn(refDate);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withOpacity(0.32)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            perm.permissionTypeLabel.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            perm.studentName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
                          ),
                        ),
                        if (isActiveOnRef && days > 1 && dayIdx > 1)
                          TextButton(
                            onPressed: () => controller.endOrDeletePermission(
                              perm,
                              endEarlyToday: true,
                            ),
                            child: Text(
                              perm.isMenstruation ? AppHelper.translate('menstruation_ended_today_btn') : AppHelper.translate('end_permission_today_btn'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        IconButton(
                          icon: const Icon(
                            Remix.delete_bin_line,
                            size: 16,
                            color: Colors.redAccent,
                          ),
                          tooltip: AppHelper.translate('delete_permission'),
                          onPressed: () => controller.endOrDeletePermission(perm),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isActiveOnRef && days > 1
                          ? AppHelper.translate(
                              'permission_valid_range_day_n_of_m',
                              args: [perm.formattedDateRange, dayIdx.toString(), days.toString()],
                            )
                          : "${AppHelper.translate('valid_period')}: ${perm.formattedDateRange}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                    if (perm.reason.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        "${AppHelper.translate('notes')}: ${perm.reason} • ${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
                        style: TextStyle(fontSize: 10.5, color: textSub),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      );
    });
  }
}
