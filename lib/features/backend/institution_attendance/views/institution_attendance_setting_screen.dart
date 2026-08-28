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

  // Kamus terjemahan hari untuk UI dibuat dinamis menggunakan getter
  Map<String, String> get dayNames => {
    'monday': AppHelper.translate("monday"),
    'tuesday': AppHelper.translate("tuesday"),
    'wednesday': AppHelper.translate("wednesday"),
    'thursday': AppHelper.translate("thursday"),
    'friday': AppHelper.translate("friday"),
    'saturday': AppHelper.translate("saturday"),
    'sunday': AppHelper.translate("sunday"),
  };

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

  Future<void> _pickTime(BuildContext context, TextEditingController ctrl) async {
    TimeOfDay initialTime = TimeOfDay.now();
    if (ctrl.text.isNotEmpty && ctrl.text.contains(':')) {
      final parts = ctrl.text.split(':');
      if (parts.length == 2) {
        initialTime = TimeOfDay(hour: int.tryParse(parts[0]) ?? 0, minute: int.tryParse(parts[1]) ?? 0);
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
        title: Text(AppHelper.translate("rules_working_hours"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      AppHelper.translate("save_changes_id"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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
                height: 48,
                child: FloatingActionButton.extended(
                  onPressed: controller.isSaving.value ? null : () => controller.saveRule(),
                  backgroundColor: theme.primaryColor,
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  label: controller.isSaving.value
                      ? const SizedBox(width: 20, height: 20, child: LoadingAnimationWidget())
                      : Row(
                          children: [
                            const Icon(Remix.save_3_line, size: 18, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate("save_id"),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000), // Diselaraskan menjadi 1000
            child: ListView(
              padding: const EdgeInsets.all(kSpacing),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSection(title: AppHelper.translate("student_attendance_schedule"), description: AppHelper.translate("set_daily_in_out_schedule"), isTeacher: false),
                const SizedBox(height: 16),
                _buildSection(title: AppHelper.translate("teacher_staff_schedule"), description: AppHelper.translate("set_special_attendance_staff"), isTeacher: true),
                const SizedBox(height: 80),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildSection({required String title, required String description, required bool isTeacher}) {
    final Map<String, DaySetting> schedules = isTeacher ? controller.teacherSchedules : controller.studentSchedules;
    final theme = Theme.of(context);

    // Menggunakan warna soft yang senada
    final Color softColor = isTeacher ? const Color(0xFFF9AC53) : const Color(0xFF6C91F2);
    final IconData sectionIcon = isTeacher ? Remix.briefcase_line : Remix.book_open_line;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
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
                  color: softColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  sectionIcon,
                  color: softColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(description, style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),
          ),

          // Daftar Jadwal Harian
          ...controller.days.map((day) {
            final daySetting = schedules[day]!;
            return _buildDailyScheduleRow(dayNames[day] ?? day, daySetting);
          }),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),
          ),

          // --- TOLERANSI CHECK-IN (MASUK) ---
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF38B2AC).withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF38B2AC).withOpacity(0.15)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Remix.login_circle_line, size: 18, color: Color(0xFF38B2AC)),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("check_in_tolerance"),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF38B2AC), fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildNumberField(AppHelper.translate("open_initial_engine"), isTeacher ? controller.teacherCheckInEarlyTolerance : controller.studentCheckInEarlyTolerance)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField(AppHelper.translate("late_boundary"), isTeacher ? controller.teacherCheckInLateTolerance : controller.studentCheckInLateTolerance)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // --- TOLERANSI CHECK-OUT (PULANG) ---
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFF7E84).withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF7E84).withOpacity(0.15)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Remix.logout_circle_line, size: 18, color: Color(0xFFFF7E84)),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("check_out_tolerance"),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF7E84), fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildNumberField(AppHelper.translate("early_leave_boundary"), isTeacher ? controller.teacherCheckOutEarlyTolerance : controller.studentCheckOutEarlyTolerance)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField(AppHelper.translate("machine_deadline"), isTeacher ? controller.teacherCheckOutLateTolerance : controller.studentCheckOutLateTolerance)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- BARIS JADWAL HARIAN ---
  Widget _buildDailyScheduleRow(String dayName, DaySetting setting) {
    return Obx(() {
      final bool isActive = setting.isActive.value;
      final theme = Theme.of(context);

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? theme.scaffoldBackgroundColor : theme.dividerColor.withOpacity(0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isActive ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.1)),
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
                  activeTrackColor: theme.primaryColor.withOpacity(0.8),
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: theme.dividerColor.withOpacity(0.15),
                  trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  splashRadius: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 55,
              child: Text(
                dayName,
                style: TextStyle(
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12,
                  color: isActive ? theme.colorScheme.onSurface : theme.colorScheme.onSurface.withOpacity(0.4),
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
                          child: Text("-", style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5))),
                        ),
                        Expanded(child: _buildTimeTrigger(setting.endTime)),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          AppHelper.translate("holiday_caps"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red),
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
    return InkWell(
      onTap: () => _pickTime(context, ctrl),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ctrl.text.isEmpty ? "--:--" : ctrl.text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            const Spacer(),
            Icon(Remix.time_line, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          ],
        ),
      ),
    );
  }

  Widget _buildNumberField(String label, TextEditingController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Text(
                AppHelper.translate("min_label"),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), fontWeight: FontWeight.bold, fontSize: 10),
              ),
            ),
            suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
          ),
        ),
      ],
    );
  }
}
