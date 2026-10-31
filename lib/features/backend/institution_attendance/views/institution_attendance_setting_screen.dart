import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 20),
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
                height: 44,
                child: FloatingActionButton.extended(
                  onPressed: controller.isSaving.value ? null : () => controller.saveRule(),
                  backgroundColor: theme.primaryColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  label: controller.isSaving.value
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: LoadingAnimationWidget(),
                        )
                      : Row(
                          children: [
                            const Icon(
                              Remix.save_3_line,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              AppHelper.translate("save_id"),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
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
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpacing,
                vertical: 12,
              ),
              physics: const BouncingScrollPhysics(),
              children: [
                // ── 1. Minimal Segmented Tab Switcher ────────────────────────
                _buildSegmentedTabBar(theme),
                const SizedBox(height: 14),

                // ── 2. Active Section ────────────────────────────────────────
                if (activeTab == 'student_default')
                  _buildStandardRuleSection(
                    title: AppHelper.translate("student_attendance_schedule"),
                    description: AppHelper.translate(
                      "default_student_schedule_desc",
                    ),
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
  // 1. MINIMAL SEGMENTED TAB SWITCHER
  // ===========================================================================
  Widget _buildSegmentedTabBar(ThemeData theme) {
    final active = controller.activeTab.value;
    final overrideCount = controller.classOverrides.length;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _subtleBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildTabButton(
              id: 'student_default',
              label: AppHelper.translate("student_attendance_schedule"),
              icon: Remix.user_smile_line,
              isSelected: active == 'student_default',
            ),
            const SizedBox(width: 4),
            _buildTabButton(
              id: 'class_overrides',
              label: AppHelper.translate("class_specific_schedule"),
              badgeText: overrideCount > 0 ? '$overrideCount' : null,
              icon: Remix.git_branch_line,
              isSelected: active == 'class_overrides',
            ),
            const SizedBox(width: 4),
            _buildTabButton(
              id: 'teacher',
              label: AppHelper.translate("teacher_staff_schedule"),
              icon: Remix.briefcase_line,
              isSelected: active == 'teacher',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String id,
    required String label,
    required IconData icon,
    required bool isSelected,
    String? badgeText,
  }) {
    final theme = Theme.of(context);
    final activeColor = theme.primaryColor;

    return InkWell(
      onTap: () => controller.activeTab.value = id,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.24) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? activeColor : theme.hintColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? activeColor : theme.hintColor,
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: activeColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: activeColor,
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
  // 2. JADWAL KHUSUS KELAS / SHIFT (MODERN MINIMALIST & MOBILE OPTIMIZED)
  // ===========================================================================
  Widget _buildClassOverridesSection(ThemeData theme) {
    final activeColor = theme.primaryColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Clean Header Card with Streamlined Add Button
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: activeColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Remix.git_branch_line,
                      color: activeColor,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      AppHelper.translate("class_schedule_overrides"),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: controller.addClassOverride,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: activeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.add_line, size: 14, color: activeColor),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate("add_schedule"),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: activeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate("class_schedule_override_desc"),
                style: TextStyle(
                  fontSize: 11,
                  color: theme.hintColor,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Empty State or List of Override Cards
        if (controller.classOverrides.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _subtleBorder),
            ),
            child: Column(
              children: [
                Icon(
                  Remix.calendar_todo_line,
                  size: 24,
                  color: theme.hintColor.withOpacity(0.4),
                ),
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate("no_class_schedule_override"),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AppHelper.translate("no_class_schedule_override_desc"),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: theme.hintColor),
                ),
              ],
            ),
          )
        else
          ...List.generate(controller.classOverrides.length, (index) {
            final overrideForm = controller.classOverrides[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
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
    final activeColor = theme.primaryColor;

    return Obx(() {
      final isExpanded = form.isExpanded.value;
      final selectedIds = form.selectedClassroomIds;

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _subtleBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row (Compact & Clean)
            InkWell(
              onTap: () => form.isExpanded.value = !isExpanded,
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(14),
                bottom: Radius.circular(isExpanded ? 0 : 14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: activeColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: activeColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            form.nameController.text.trim().isEmpty ? '${AppHelper.translate("shift_group")} #${index + 1}' : form.nameController.text,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            selectedIds.isEmpty ? AppHelper.translate("no_classes_selected") : '${selectedIds.length} ${AppHelper.translate("selected")}: ${selectedIds.map(controller.getClassroomName).join(", ")}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: selectedIds.isEmpty ? const Color(0xFFD97706) : theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _confirmDeleteOverride(index, theme),
                      icon: const Icon(
                        Remix.delete_bin_6_line,
                        size: 15,
                        color: Color(0xFFE11D48),
                      ),
                      tooltip: AppHelper.translate("delete_schedule"),
                    ),
                    Icon(
                      isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                      size: 16,
                      color: theme.hintColor,
                    ),
                  ],
                ),
              ),
            ),

            if (isExpanded) ...[
              Divider(height: 1, color: _subtleBorder),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Group Name Field
                    Text(
                      AppHelper.translate("schedule_name"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: form.nameController,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate("schedule_name_hint"),
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: theme.hintColor,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: _subtleBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: _subtleBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: activeColor.withOpacity(0.4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 2. Interactive Classroom Selection Tile & Removable Mini Chips
                    _buildClassPickerTile(index, form, theme),
                    const SizedBox(height: 14),

                    Divider(height: 1, color: _subtleBorder),
                    const SizedBox(height: 12),

                    // 3. Daily Schedules
                    ...controller.days.map((day) {
                      final daySetting = form.schedules[day]!;
                      return _buildDailyScheduleRow(
                        dayNames[day] ?? day,
                        daySetting,
                      );
                    }),
                    const SizedBox(height: 10),

                    // 4. Tolerances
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
  // CLASSROOM PICKER TILE & BOTTOM SHEET (MOBILE-FIRST CLEAN SELECTION)
  // ===========================================================================
  Widget _buildClassPickerTile(
    int overrideIndex,
    ClassScheduleOverrideForm form,
    ThemeData theme,
  ) {
    final activeColor = theme.primaryColor;
    final selectedIds = form.selectedClassroomIds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _openClassroomPickerModal(overrideIndex, form),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _subtleBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.community_line,
                  size: 15,
                  color: selectedIds.isEmpty ? theme.hintColor : activeColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("select_classes"),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        selectedIds.isEmpty ? AppHelper.translate("tap_to_select_classes") : '${selectedIds.length} ${AppHelper.translate("selected")}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: selectedIds.isEmpty ? const Color(0xFFD97706) : activeColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: activeColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedIds.isEmpty ? AppHelper.translate("add") : AppHelper.translate("edit"),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: activeColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Remix.arrow_right_s_line,
                        size: 12,
                        color: activeColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Removable Mini Preview Chips
        if (selectedIds.isNotEmpty) ...[
          const SizedBox(height: 7),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: selectedIds.map((cId) {
              final className = controller.getClassroomName(cId);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: activeColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      className,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: activeColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => controller.toggleClassroomInOverride(
                        overrideIndex,
                        cId,
                      ),
                      borderRadius: BorderRadius.circular(4),
                      child: Icon(Remix.close_line, size: 11, color: activeColor),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  void _openClassroomPickerModal(
    int overrideIndex,
    ClassScheduleOverrideForm form,
  ) {
    controller.classroomSearchQuery.value = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        final activeColor = theme.primaryColor;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalContext).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Bottomsheet handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Title bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("select_classes"),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Obx(
                            () => Text(
                              '${form.selectedClassroomIds.length} ${AppHelper.translate("selected")}',
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.hintColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.close_line, size: 20),
                      onPressed: () => Navigator.pop(modalContext),
                    ),
                  ],
                ),
              ),

              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (val) => controller.classroomSearchQuery.value = val,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate("search_class"),
                      hintStyle: TextStyle(
                        fontSize: 11.5,
                        color: theme.hintColor,
                      ),
                      prefixIcon: Icon(
                        Remix.search_line,
                        size: 15,
                        color: theme.hintColor,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: theme.scaffoldBackgroundColor,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: _subtleBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: _subtleBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: activeColor.withOpacity(0.4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Classrooms List
              Expanded(
                child: Obx(() {
                  final classrooms = controller.filteredClassroomsForPicker;

                  if (classrooms.isEmpty) {
                    return Center(
                      child: Text(
                        AppHelper.translate("no_data_found"),
                        style: TextStyle(fontSize: 12, color: theme.hintColor),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    physics: const BouncingScrollPhysics(),
                    itemCount: classrooms.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: _subtleBorder),
                    itemBuilder: (_, i) {
                      final cls = classrooms[i];
                      final cId = cls.id ?? '';

                      return Obx(() {
                        final isChecked = form.selectedClassroomIds.contains(
                          cId,
                        );
                        final assignedOther = controller.getAssignedOverrideName(
                          cId,
                          excludeIndex: overrideIndex,
                        );

                        return InkWell(
                          onTap: () => controller.toggleClassroomInOverride(
                            overrideIndex,
                            cId,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 6,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isChecked ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                  size: 16,
                                  color: isChecked ? activeColor : theme.hintColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cls.name ?? cId,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: isChecked ? FontWeight.w600 : FontWeight.w400,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      if (cls.code != null && cls.code!.isNotEmpty)
                                        Text(
                                          '#${cls.code}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme.hintColor,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (!isChecked && assignedOther != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.dividerColor.withOpacity(
                                        0.06,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      assignedOther,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: theme.hintColor,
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

              // Bottom Button
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.of(modalContext).padding.bottom + 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(modalContext),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      AppHelper.translate("done"),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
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

  void _confirmDeleteOverride(int index, ThemeData theme) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate("confirm_delete_schedule"),
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        content: Text(
          AppHelper.translate("confirm_delete_schedule_desc"),
          style: TextStyle(fontSize: 12, color: theme.hintColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("close"),
              style: TextStyle(color: theme.hintColor, fontSize: 12),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.pop(dialogCtx);
              controller.removeClassOverride(index);
            },
            child: Text(
              AppHelper.translate("delete_schedule"),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. REGULAR STUDENT & TEACHER RULE SECTION
  // ===========================================================================
  Widget _buildStandardRuleSection({
    required String title,
    required String description,
    required bool isTeacher,
  }) {
    final Map<String, DaySetting> schedules = isTeacher ? controller.teacherSchedules : controller.studentSchedules;
    final theme = Theme.of(context);
    final activeColor = theme.primaryColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: activeColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isTeacher ? Remix.briefcase_line : Remix.user_smile_line,
                  color: activeColor,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(fontSize: 11, color: theme.hintColor),
                    ),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: _subtleBorder),
          ),

          ...controller.days.map((day) {
            final daySetting = schedules[day]!;
            return _buildDailyScheduleRow(dayNames[day] ?? day, daySetting);
          }),

          const SizedBox(height: 10),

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

  // ===========================================================================
  // 4. DAILY SCHEDULE ROW & TOLERANCES (MODERN, CLEAN, NOT BULKY)
  // ===========================================================================
  Widget _buildDailyScheduleRow(String dayName, DaySetting setting) {
    return Obx(() {
      final bool isActive = setting.isActive.value;
      final theme = Theme.of(context);

      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? theme.scaffoldBackgroundColor.withOpacity(0.7) : theme.dividerColor.withOpacity(0.02),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive ? theme.primaryColor.withOpacity(0.12) : _subtleBorder,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              height: 22,
              child: Transform.scale(
                scale: 0.72,
                child: Switch(
                  value: isActive,
                  padding: EdgeInsets.zero,
                  onChanged: (val) => setting.isActive.value = val,
                  activeColor: Colors.white,
                  activeTrackColor: theme.primaryColor,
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
            const SizedBox(width: 6),
            SizedBox(
              width: 58,
              child: Text(
                dayName,
                style: TextStyle(
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 11.5,
                  color: isActive ? theme.colorScheme.onSurface : theme.hintColor,
                ),
              ),
            ),

            Expanded(
              child: isActive
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _buildTimeTriggerPill(setting.startTime),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Text(
                            "–",
                            style: TextStyle(
                              color: theme.hintColor,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        _buildTimeTriggerPill(setting.endTime),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withOpacity(0.07),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          AppHelper.translate("holiday_caps"),
                          style: const TextStyle(
                            fontSize: 9.5,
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

  Widget _buildTimeTriggerPill(TextEditingController ctrl) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => _pickTime(context, ctrl),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _subtleBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ctrl.text.isEmpty ? "--:--" : ctrl.text,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Remix.time_line, size: 12, color: theme.hintColor),
          ],
        ),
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
        _buildToleranceRow(
          title: AppHelper.translate("check_in_tolerance"),
          icon: Remix.login_circle_line,
          color: const Color(0xFF10B981),
          ctrl1: inEarlyCtrl,
          label1: AppHelper.translate("open_initial_engine"),
          ctrl2: inLateCtrl,
          label2: AppHelper.translate("late_boundary"),
        ),
        const SizedBox(height: 8),
        _buildToleranceRow(
          title: AppHelper.translate("check_out_tolerance"),
          icon: Remix.logout_circle_line,
          color: const Color(0xFFF43F5E),
          ctrl1: outEarlyCtrl,
          label1: AppHelper.translate("early_leave_boundary"),
          ctrl2: outLateCtrl,
          label2: AppHelper.translate("machine_deadline"),
        ),
      ],
    );
  }

  Widget _buildToleranceRow({
    required String title,
    required IconData icon,
    required Color color,
    required TextEditingController ctrl1,
    required String label1,
    required TextEditingController ctrl2,
    required String label2,
  }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: color,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildCompactNumberField(label1, ctrl1)),
              const SizedBox(width: 8),
              Expanded(child: _buildCompactNumberField(label2, ctrl2)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactNumberField(String label, TextEditingController ctrl) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: theme.hintColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 34,
          child: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: theme.cardColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(color: _subtleBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(color: _subtleBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(
                  color: theme.primaryColor.withOpacity(0.4),
                ),
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(7.0),
                child: Text(
                  AppHelper.translate("min_label"),
                  style: TextStyle(
                    color: theme.hintColor,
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
