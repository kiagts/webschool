import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/attendance_setting_controller.dart';

class InstitutionAttendanceSettingScreen extends StatefulWidget {
  const InstitutionAttendanceSettingScreen({super.key});

  @override
  State<InstitutionAttendanceSettingScreen> createState() => _InstitutionAttendanceSettingScreenState();
}

class _InstitutionAttendanceSettingScreenState extends State<InstitutionAttendanceSettingScreen> {
  late AttendanceSettingController controller;

  // Kamus terjemahan hari untuk UI
  final Map<String, String> dayNames = {
    'monday': 'Senin',
    'tuesday': 'Selasa',
    'wednesday': 'Rabu',
    'thursday': 'Kamis',
    'friday': 'Jumat',
    'saturday': 'Sabtu',
    'sunday': 'Minggu',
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

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Attendance Rules & Settings", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
        actions: [
          if (isDesktop)
            Obx(
              () => Padding(
                padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
                child: DynamicButton(
                  onTap: controller.isSaving.value ? null : () => controller.saveRule(),
                  backgroundColor: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(10),
                  isLoading: controller.isSaving.value,
                  builder: (isHovered) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      "Simpan",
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
              () => FloatingActionButton.extended(
                onPressed: controller.isSaving.value ? null : () => controller.saveRule(),
                backgroundColor: Theme.of(context).primaryColor,
                elevation: 4,
                label: controller.isSaving.value
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Row(
                        children: [
                          Icon(EvaIcons.saveOutline, size: 18, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            "Simpan",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: ListView(
              padding: const EdgeInsets.all(kSpacing),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSection(title: "Jadwal Absensi Siswa", description: "Atur jadwal jam masuk dan pulang per hari.", isTeacher: false),
                const SizedBox(height: 16),
                _buildSection(title: "Jadwal Guru & Staf", description: "Atur kehadiran khusus untuk staf pengajar.", isTeacher: true),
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

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isTeacher ? EvaIcons.briefcaseOutline : EvaIcons.bookOpenOutline,
                  color: Theme.of(context).primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    Text(description, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),

          // Daftar Jadwal Harian
          ...controller.days.map((day) {
            final daySetting = schedules[day]!;
            return _buildDailyScheduleRow(dayNames[day]!, daySetting);
          }),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),

          // --- TOLERANSI CHECK-IN (MASUK) ---
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(EvaIcons.logInOutline, size: 16, color: Colors.blue),
                    SizedBox(width: 8),
                    Text(
                      "Toleransi Absen Masuk",
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildNumberField("Buka Mesin Awal", isTeacher ? controller.teacherCheckInEarlyTolerance : controller.studentCheckInEarlyTolerance)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField("Batas Terlambat", isTeacher ? controller.teacherCheckInLateTolerance : controller.studentCheckInLateTolerance)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // --- TOLERANSI CHECK-OUT (PULANG) ---
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(EvaIcons.logOutOutline, size: 16, color: Colors.orange),
                    SizedBox(width: 8),
                    Text(
                      "Toleransi Absen Pulang",
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildNumberField("Batas Pulang Cepat", isTeacher ? controller.teacherCheckOutEarlyTolerance : controller.studentCheckOutEarlyTolerance)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField("Batas Akhir Mesin", isTeacher ? controller.teacherCheckOutLateTolerance : controller.studentCheckOutLateTolerance)),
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

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).dividerColor.withOpacity(0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isActive ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            // --- SWITCH YG LEBIH SOFT & COMPACT ---
            SizedBox(
              height: 24,
              child: Transform.scale(
                scale: 0.75,
                child: Switch(
                  value: isActive,
                  padding: EdgeInsets.zero,
                  onChanged: (val) => setting.isActive.value = val,
                  activeColor: Colors.white,
                  activeTrackColor: Theme.of(context).primaryColor.withOpacity(0.8),
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.15),
                  trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  splashRadius: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Nama Hari
            SizedBox(
              width: 55,
              child: Text(
                dayName,
                style: TextStyle(
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12,
                  color: isActive ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                ),
              ),
            ),

            // Kolom Waktu (Jika Aktif)
            Expanded(
              child: isActive
                  ? Row(
                      children: [
                        Expanded(child: _buildTimeTrigger(setting.startTime)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text("-", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                        ),
                        Expanded(child: _buildTimeTrigger(setting.endTime)),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: const Text(
                          "LIBUR",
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

  // --- TRIGGER TIME PICKER COMPACT ---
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
            const SizedBox(width: 6),
            Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
                "min",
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
