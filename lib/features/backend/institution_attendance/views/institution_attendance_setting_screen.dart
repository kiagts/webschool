import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/attendance_setting_controller.dart';

class InstitutionAttendanceSettingScreen extends StatefulWidget {
  const InstitutionAttendanceSettingScreen({super.key});

  @override
  State<InstitutionAttendanceSettingScreen> createState() => _InstitutionAttendanceSettingScreenState();
}

class _InstitutionAttendanceSettingScreenState extends State<InstitutionAttendanceSettingScreen> {
  late AttendanceSettingController controller;

  Map<String, String> get dayNames => {
    'monday': AppHelper.translate("monday"),
    'tuesday': AppHelper.translate("tuesday"),
    'wednesday': AppHelper.translate("wednesday"),
    'thursday': AppHelper.translate("thursday"),
    'friday': AppHelper.translate("friday"),
    'saturday': AppHelper.translate("saturday"),
    'sunday': AppHelper.translate("sunday"),
  };

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _subtleBorder => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.06);

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceSettingController(context: context));
  }

  @override
  void dispose() {
    Get.delete<AttendanceSettingController>();
    super.dispose();
  }

  Future<void> _pickTime(
    BuildContext context,
    TextEditingController ctrl,
  ) async {
    TimeOfDay initialTime = TimeOfDay.now();
    if (ctrl.text.isNotEmpty && ctrl.text.contains(':')) {
      final parts = ctrl.text.split(':');
      if (parts.length == 2) {
        initialTime = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      ctrl.text = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("rules_working_hours"),
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (isDesktop)
            Obx(
              () => Padding(
                padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
                child: DynamicButton(
                  onTap: controller.isSaving.value ? null : () => controller.saveRule(),
                  backgroundColor: theme.primaryColor,
                  borderRadius: BorderRadius.circular(10),
                  isLoading: controller.isSaving.value,
                  builder: (isHovered) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      AppHelper.translate("save_changes_id"),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !isDesktop
          ? Obx(
              () => SizedBox(
                height: 46,
                child: FloatingActionButton.extended(
                  onPressed: controller.isSaving.value ? null : () => controller.saveRule(),
                  backgroundColor: theme.primaryColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  label: controller.isSaving.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: LoadingAnimationWidget(),
                        )
                      : Row(
                          children: [
                            const Icon(
                              Remix.save_3_line,
                              size: 17,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate("save_id"),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final activeTab = controller.activeTab.value;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(kSpacing),
              physics: const BouncingScrollPhysics(),
              children: [
                // ── 1. Segmented Category Switcher ───────────────────────────
                _buildCategoryTabBar(theme),
                const SizedBox(height: 16),

                // ── 2. Active Section Content ────────────────────────────────
                if (activeTab == 'student_default')
                  _buildStandardRuleSection(
                    title: AppHelper.translate("student_attendance_schedule"),
                    description: '${AppHelper.translate("set_daily_in_out_schedule")} (Berlaku default untuk semua kelas reguler)',
                    isTeacher: false,
                  )
                else if (activeTab == 'class_overrides')
                  _buildClassOverridesSection(theme)
                else
                  _buildStandardRuleSection(
                    title: AppHelper.translate("teacher_staff_schedule"),
                    description: AppHelper.translate(
                      "set_special_attendance_staff",
                    ),
                    isTeacher: true,
                  ),

                const SizedBox(height: 80),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // 1. TOP SEGMENTED TAB BAR
  // ===========================================================================
  Widget _buildCategoryTabBar(ThemeData theme) {
    final active = controller.activeTab.value;
    final overrideCount = controller.classOverrides.length;
    final classCount = controller.totalOverriddenClassesCount;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _subtleBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildTabPill(
              id: 'student_default',
              label: AppHelper.translate("student_attendance_schedule"),
              icon: Remix.book_open_line,
              accentColor: const Color(0xFF3B82F6),
              isSelected: active == 'student_default',
            ),
            const SizedBox(width: 6),
            _buildTabPill(
              id: 'class_overrides',
              label: 'Jadwal Khusus Kelas / Shift',
              badgeText: overrideCount > 0 ? '$overrideCount Grup • $classCount Kelas' : null,
              icon: Remix.git_branch_line,
              accentColor: const Color(0xFF6366F1),
              isSelected: active == 'class_overrides',
            ),
            const SizedBox(width: 6),
            _buildTabPill(
              id: 'teacher',
              label: AppHelper.translate("teacher_staff_schedule"),
              icon: Remix.briefcase_line,
              accentColor: const Color(0xFFF59E0B),
              isSelected: active == 'teacher',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabPill({
    required String id,
    required String label,
    required IconData icon,
    required Color accentColor,
    required bool isSelected,
    String? badgeText,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => controller.activeTab.value = id,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? accentColor.withOpacity(0.28) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? accentColor : theme.hintColor,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? accentColor : theme.colorScheme.onSurface.withOpacity(0.75),
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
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

  // ===========================================================================
  // 2. CUSTOM PER-CLASS / SHIFT SCHEDULE OVERRIDES SECTION
  // ===========================================================================
  Widget _buildClassOverridesSection(ThemeData theme) {
    const Color accentColor = Color(0xFF6366F1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Info & Add Override Banner Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _subtleBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Remix.git_branch_line,
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jadwal Masuk & Pulang Berbeda Per Kelas / Shift',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Buat grup jadwal khusus untuk kelas yang memiliki jam masuk/pulang berbeda (misal: Shift Siang, Kelas Praktik, atau Kelas XII). Kelas yang tidak dipilih di sini otomatis mengikuti Jadwal Siswa Reguler.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.hintColor,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: controller.addClassOverride,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.add_line, size: 16, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        'Tambah Jadwal',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (controller.classOverrides.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _subtleBorder),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Remix.calendar_todo_line,
                    size: 28,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Belum Ada Jadwal Khusus Kelas',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Saat ini seluruh kelas menggunakan Jadwal Siswa Reguler.\nKlik "+ Tambah Jadwal" jika ada kelas dengan jam masuk atau pulang berbeda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.hintColor,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          )
        else
          ...List.generate(controller.classOverrides.length, (index) {
            final overrideForm = controller.classOverrides[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildClassOverrideCard(index, overrideForm, theme),
            );
          }),
      ],
    );
  }

  Widget _buildClassOverrideCard(
    int index,
    ClassScheduleOverrideForm form,
    ThemeData theme,
  ) {
    const Color accentColor = Color(0xFF6366F1);

    return Obx(() {
      final isExpanded = form.isExpanded.value;
      final selectedIds = form.selectedClassroomIds;

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _subtleBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Header
            InkWell(
              onTap: () => form.isExpanded.value = !isExpanded,
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(16),
                bottom: Radius.circular(isExpanded ? 0 : 16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            form.nameController.text.trim().isEmpty ? 'Jadwal Khusus #${index + 1}' : form.nameController.text,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedIds.isEmpty ? 'Belum ada kelas dipilih (Pilih kelas di bawah)' : '${selectedIds.length} Kelas: ${selectedIds.map(controller.getClassroomName).join(", ")}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: selectedIds.isEmpty ? const Color(0xFFD97706) : theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => controller.removeClassOverride(index),
                      icon: const Icon(
                        Remix.delete_bin_6_line,
                        size: 17,
                        color: Color(0xFFE11D48),
                      ),
                      tooltip: 'Hapus Jadwal Khusus',
                    ),
                    Icon(
                      isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                      size: 18,
                      color: theme.hintColor,
                    ),
                  ],
                ),
              ),
            ),

            if (isExpanded) ...[
              Divider(height: 1, color: _subtleBorder),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Schedule Group Name Input
                    Text(
                      'Nama Jadwal / Shift',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.75),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: form.nameController,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Contoh: Shift Siang / Kelas XII Praktik / Kelas X',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: theme.hintColor,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: theme.scaffoldBackgroundColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: _subtleBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: _subtleBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: accentColor.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Classroom Multi-Select Chips
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pilih Kelas yang Mengikuti Jadwal Ini (${selectedIds.length} dipilih)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface.withOpacity(
                              0.75,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (controller.availableClassrooms.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Tidak ada data kelas ditemukan.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.hintColor,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: controller.availableClassrooms.map((cls) {
                          final cId = cls.id ?? '';
                          final isSelected = selectedIds.contains(cId);
                          final otherGroupName = controller.getAssignedOverrideName(
                            cId,
                            excludeIndex: index,
                          );

                          return InkWell(
                            onTap: () => controller.toggleClassroomInOverride(
                              index,
                              cId,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? accentColor.withOpacity(0.12) : theme.scaffoldBackgroundColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected ? accentColor.withOpacity(0.35) : _subtleBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                    size: 13,
                                    color: isSelected ? accentColor : theme.hintColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    cls.name ?? cId,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                      color: isSelected ? accentColor : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  if (!isSelected && otherGroupName != null) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '($otherGroupName)',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: theme.hintColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 18),
                    Divider(height: 1, color: _subtleBorder),
                    const SizedBox(height: 14),

                    // 3. Daily Schedules for this Class Override
                    ...controller.days.map((day) {
                      final daySetting = form.schedules[day]!;
                      return _buildDailyScheduleRow(
                        dayNames[day] ?? day,
                        daySetting,
                      );
                    }),

                    const SizedBox(height: 12),

                    // 4. Check-In & Check-Out Tolerances for this Class Override
                    _buildTolerancePairCards(
                      inEarlyCtrl: form.checkInEarlyTolerance,
                      inLateCtrl: form.checkInLateTolerance,
                      outEarlyCtrl: form.checkOutEarlyTolerance,
                      outLateCtrl: form.checkOutLateTolerance,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // 3. STANDARD STUDENT / TEACHER RULE SECTION
  // ===========================================================================
  Widget _buildStandardRuleSection({
    required String title,
    required String description,
    required bool isTeacher,
  }) {
    final Map<String, DaySetting> schedules = isTeacher ? controller.teacherSchedules : controller.studentSchedules;
    final theme = Theme.of(context);

    final Color softColor = isTeacher ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6);
    final IconData sectionIcon = isTeacher ? Remix.briefcase_line : Remix.book_open_line;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: softColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(sectionIcon, color: softColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(fontSize: 11.5, color: theme.hintColor),
                    ),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: _subtleBorder),
          ),

          // Daftar Jadwal Harian
          ...controller.days.map((day) {
            final daySetting = schedules[day]!;
            return _buildDailyScheduleRow(dayNames[day] ?? day, daySetting);
          }),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: _subtleBorder),
          ),

          _buildTolerancePairCards(
            inEarlyCtrl: isTeacher ? controller.teacherCheckInEarlyTolerance : controller.studentCheckInEarlyTolerance,
            inLateCtrl: isTeacher ? controller.teacherCheckInLateTolerance : controller.studentCheckInLateTolerance,
            outEarlyCtrl: isTeacher ? controller.teacherCheckOutEarlyTolerance : controller.studentCheckOutEarlyTolerance,
            outLateCtrl: isTeacher ? controller.teacherCheckOutLateTolerance : controller.studentCheckOutLateTolerance,
          ),
        ],
      ),
    );
  }

  Widget _buildTolerancePairCards({
    required TextEditingController inEarlyCtrl,
    required TextEditingController inLateCtrl,
    required TextEditingController outEarlyCtrl,
    required TextEditingController outLateCtrl,
  }) {
    return Column(
      children: [
        // --- TOLERANSI CHECK-IN (MASUK) ---
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF10B981).withOpacity(0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Remix.login_circle_line,
                    size: 17,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("check_in_tolerance"),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF10B981),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildNumberField(
                      AppHelper.translate("open_initial_engine"),
                      inEarlyCtrl,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildNumberField(
                      AppHelper.translate("late_boundary"),
                      inLateCtrl,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // --- TOLERANSI CHECK-OUT (PULANG) ---
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF43F5E).withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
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
                    size: 17,
                    color: Color(0xFFF43F5E),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("check_out_tolerance"),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF43F5E),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildNumberField(
                      AppHelper.translate("early_leave_boundary"),
                      outEarlyCtrl,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildNumberField(
                      AppHelper.translate("machine_deadline"),
                      outLateCtrl,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- BARIS JADWAL HARIAN ---
  Widget _buildDailyScheduleRow(String dayName, DaySetting setting) {
    return Obx(() {
      final bool isActive = setting.isActive.value;
      final theme = Theme.of(context);

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? theme.scaffoldBackgroundColor : theme.dividerColor.withOpacity(0.02),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isActive ? theme.primaryColor.withOpacity(0.16) : _subtleBorder,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              height: 24,
              child: Transform.scale(
                scale: 0.75,
                child: Switch(
                  value: isActive,
                  padding: EdgeInsets.zero,
                  onChanged: (val) => setting.isActive.value = val,
                  activeColor: Colors.white,
                  activeTrackColor: theme.primaryColor.withOpacity(0.85),
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: theme.dividerColor.withOpacity(0.15),
                  trackOutlineColor: WidgetStateProperty.all(
                    Colors.transparent,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  splashRadius: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 64,
              child: Text(
                dayName,
                style: TextStyle(
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 12,
                  color: isActive ? theme.colorScheme.onSurface : theme.hintColor,
                ),
              ),
            ),

            Expanded(
              child: isActive
                  ? Row(
                      children: [
                        Expanded(child: _buildTimeTrigger(setting.startTime)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            "-",
                            style: TextStyle(color: theme.hintColor),
                          ),
                        ),
                        Expanded(child: _buildTimeTrigger(setting.endTime)),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          AppHelper.translate("holiday_caps"),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFE11D48),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildTimeTrigger(TextEditingController ctrl) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => _pickTime(context, ctrl),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _subtleBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ctrl.text.isEmpty ? "--:--" : ctrl.text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
            const Spacer(),
            Icon(Remix.time_line, size: 13.5, color: theme.hintColor),
          ],
        ),
      ),
    );
  }

  Widget _buildNumberField(String label, TextEditingController ctrl) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: theme.hintColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: theme.scaffoldBackgroundColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 9,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: _subtleBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: _subtleBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(
                color: theme.primaryColor.withOpacity(0.45),
              ),
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(9.0),
              child: Text(
                AppHelper.translate("min_label"),
                style: TextStyle(
                  color: theme.hintColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
              ),
            ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 0,
              minHeight: 0,
            ),
          ),
        ),
      ],
    );
  }
}
