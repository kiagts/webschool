import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/attendance_setting_controller.dart';

class InstitutionAttendanceSettingScreen extends StatefulWidget {
  const InstitutionAttendanceSettingScreen({super.key});

  @override
  State<InstitutionAttendanceSettingScreen> createState() => _InstitutionAttendanceSettingScreenState();
}

class _InstitutionAttendanceSettingScreenState extends State<InstitutionAttendanceSettingScreen> {
  late AttendanceSettingController controller;
  final List<String> days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Attendance Rules & Settings", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        actions: [
          Obx(
            () => Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: controller.isSaving.value ? null : () => controller.saveRule(),
                backgroundColor: Theme.of(context).primaryColor,
                borderRadius: BorderRadius.circular(8),
                isLoading: controller.isSaving.value,
                builder: (isHovered) => const Text(
                  "Save Changes",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return ListView(
          padding: const EdgeInsets.all(kSpacing),
          children: [
            _buildSection(title: "Student Rules", isTeacher: false),
            const SizedBox(height: 24),
            _buildSection(title: "Teacher & Staff Rules", isTeacher: true),
          ],
        );
      }),
    );
  }

  Widget _buildSection({required String title, required bool isTeacher}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isTeacher ? EvaIcons.briefcaseOutline : EvaIcons.bookOpenOutline, color: Theme.of(context).primaryColor),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const Divider(height: 32),

          const Text("Active Workdays", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: days.map((day) {
              return Obx(() {
                final isSelected = (isTeacher ? controller.teacherWorkdays : controller.studentWorkdays).contains(day);
                return FilterChip(
                  label: Text(day.capitalizeFirst!),
                  selected: isSelected,
                  selectedColor: Theme.of(context).primaryColor.withOpacity(0.2),
                  checkmarkColor: Theme.of(context).primaryColor,
                  onSelected: (val) => controller.toggleWorkday(day, isTeacher),
                );
              });
            }).toList(),
          ),

          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _buildTextField("Start Time (HH:mm)", isTeacher ? controller.teacherStartTime : controller.studentStartTime)),
              const SizedBox(width: 16),
              Expanded(child: _buildTextField("End Time (HH:mm)", isTeacher ? controller.teacherEndTime : controller.studentEndTime)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildTextField("Early Tolerance (mins)", isTeacher ? controller.teacherCheckInEarlyTolerance : controller.studentCheckInEarlyTolerance)),
              const SizedBox(width: 16),
              Expanded(child: _buildTextField("Late Tolerance (mins)", isTeacher ? controller.teacherCheckInLateTolerance : controller.studentCheckInLateTolerance)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
          ),
        ),
      ],
    );
  }
}
