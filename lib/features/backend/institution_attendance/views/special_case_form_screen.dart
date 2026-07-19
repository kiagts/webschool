import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/special_case_form_controller.dart';

class SpecialCaseFormScreen extends StatefulWidget {
  final AttendanceSpecialCaseModel? existingCase;

  const SpecialCaseFormScreen({super.key, this.existingCase});

  @override
  State<SpecialCaseFormScreen> createState() => _SpecialCaseFormScreenState();
}

class _SpecialCaseFormScreenState extends State<SpecialCaseFormScreen> {
  late SpecialCaseFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(SpecialCaseFormController(context: context, existingCase: widget.existingCase));
  }

  @override
  void dispose() {
    Get.delete<SpecialCaseFormController>();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: Theme.of(context).primaryColor),
        ),
        child: child!,
      ),
    );
    if (picked != null) controller.selectedDate.value = picked;
  }

  Future<void> _pickTime(bool isStart) async {
    final initialTime = isStart ? (controller.startTime.value ?? const TimeOfDay(hour: 7, minute: 0)) : (controller.endTime.value ?? const TimeOfDay(hour: 15, minute: 0));

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: Theme.of(context).primaryColor),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      if (isStart) {
        controller.startTime.value = picked;
      } else {
        controller.endTime.value = picked;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final isEdit = widget.existingCase != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(isEdit ? "Edit Special Case" : "Tambah Special Case", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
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
                  onTap: controller.isSaving.value ? null : () => controller.saveCase(),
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
                onPressed: controller.isSaving.value ? null : () => controller.saveCase(),
                backgroundColor: Theme.of(context).primaryColor,
                elevation: 4,
                label: controller.isSaving.value
                    ? const SizedBox(width: 20, height: 20, child: LoadingAnimationWidget())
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
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(kSpacing),
            physics: const BouncingScrollPhysics(),
            children: [
              _buildGeneralSection(),
              const SizedBox(height: 16),
              _buildRuleSection(),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  // --- SECTIONS ---

  Widget _buildGeneralSection() {
    return _buildCardWrapper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader("Informasi Umum", EvaIcons.infoOutline, Colors.blue),
          const SizedBox(height: 20),
          _buildTextField("Judul Kasus / Acara", controller.titleController, hint: "Contoh: Libur Nasional Kemerdekaan"),
          const SizedBox(height: 16),
          _buildTextField("Deskripsi Singkat", controller.descriptionController, maxLines: 3, hint: "Jelaskan alasan pengecualian jadwal ini..."),
          const SizedBox(height: 16),
          const Text(
            "Tanggal Acara",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
          ),
          const SizedBox(height: 6),
          Obx(
            () => InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                ),
                child: Row(
                  children: [
                    Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).primaryColor),
                    const SizedBox(width: 12),
                    Text(
                      controller.selectedDate.value != null ? DateFormat('EEEE, dd MMMM yyyy').format(controller.selectedDate.value!) : "Pilih Tanggal",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: controller.selectedDate.value != null ? FontWeight.bold : FontWeight.normal,
                        color: controller.selectedDate.value != null ? Theme.of(context).colorScheme.onSurface : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleSection() {
    return _buildCardWrapper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader("Aturan & Waktu", EvaIcons.settings2Outline, Colors.orange),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: _buildDropdownField("Tipe Pengecualian", controller.selectedType, [
                  const DropdownMenuItem(value: 'holiday', child: Text("Hari Libur")),
                  const DropdownMenuItem(value: 'early_dismissal', child: Text("Pulang Cepat")),
                  const DropdownMenuItem(value: 'late_start', child: Text("Masuk Terlambat")),
                  const DropdownMenuItem(value: 'special_hours', child: Text("Jam Khusus")),
                  const DropdownMenuItem(value: 'other', child: Text("Lainnya")),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDropdownField("Target Peserta", controller.selectedParticipant, [
                  const DropdownMenuItem(value: 'all', child: Text("Semua (Guru & Siswa)")),
                  const DropdownMenuItem(value: 'teacher', child: Text("Hanya Guru")),
                  const DropdownMenuItem(value: 'student', child: Text("Hanya Siswa")),
                  const DropdownMenuItem(value: 'classroom', child: Text("Kelas Spesifik")),
                ]),
              ),
            ],
          ),

          // --- CLASS SELECTION ---
          Obx(() {
            if (controller.selectedParticipant.value != 'classroom') return const SizedBox.shrink();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const Text(
                  "Pilih Kelas",
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                if (controller.isFetchingClasses.value)
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(height: 20, width: 20, child: LoadingAnimationWidget()),
                  )
                else if (controller.availableClasses.isEmpty)
                  Text("Tidak ada kelas yang tersedia.", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: controller.availableClasses.map((cls) {
                      final isSelected = controller.selectedClassIds.contains(cls['id']);
                      return FilterChip(
                        label: Text(
                          cls['name'],
                          style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                        selectedColor: Theme.of(context).primaryColor.withOpacity(0.1),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.1)),
                        ),
                        showCheckmark: false,
                        selected: isSelected,
                        onSelected: (val) {
                          if (val) {
                            controller.selectedClassIds.add(cls['id']);
                          } else {
                            controller.selectedClassIds.remove(cls['id']);
                          }
                        },
                      );
                    }).toList(),
                  ),
              ],
            );
          }),

          const SizedBox(height: 16),

          // --- TIME PICKERS ---
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Jam Masuk (Opsional)",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(isStart: true),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Jam Pulang (Opsional)",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(isStart: false),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
          Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
          const SizedBox(height: 16),

          // --- SECTION: TOLERANSI KHUSUS (OVERRIDE) ---
          const Text(
            "Pengecualian Toleransi Waktu (Opsional)",
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            "Kosongkan jika ingin mengikuti pengaturan master sekolah.",
            style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
          ),
          const SizedBox(height: 16),

          // Check-in Tolerance Box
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
                    Expanded(child: _buildNumberField("Buka Mesin Awal", controller.checkInEarlyToleranceCtrl)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField("Batas Terlambat", controller.checkInLateToleranceCtrl)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Check-out Tolerance Box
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
                    Expanded(child: _buildNumberField("Batas Pulang Cepat", controller.checkOutEarlyToleranceCtrl)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildNumberField("Batas Akhir Mesin", controller.checkOutLateToleranceCtrl)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
          const SizedBox(height: 16),

          // --- ALLOW REGULAR ATTENDANCE SWITCH ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Izinkan Absensi Harian", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text("Jika aktif, scanner absen reguler tetap bisa digunakan.", style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                    ],
                  ),
                ),
                SizedBox(
                  height: 24,
                  child: Transform.scale(
                    scale: 0.8,
                    child: Obx(
                      () => Switch(
                        value: controller.allowDailyAttendance.value,
                        onChanged: (val) => controller.allowDailyAttendance.value = val,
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- REUSABLE UI COMPONENTS ---

  Widget _buildCardWrapper({required Widget child}) {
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
      child: child,
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildTextField(String label, TextEditingController ctrl, {int maxLines = 1, String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), fontSize: 13),
            isDense: true,
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField(String label, RxString rxValue, List<DropdownMenuItem<String>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        const SizedBox(height: 6),
        Obx(
          () => Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: rxValue.value,
                isExpanded: true,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                dropdownColor: Theme.of(context).cardColor,
                items: items,
                onChanged: (val) {
                  if (val != null) {
                    rxValue.value = val;
                    if (val != 'classroom') {
                      controller.selectedClassIds.clear();
                    }
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeTrigger({required bool isStart}) {
    return Obx(() {
      final time = isStart ? controller.startTime.value : controller.endTime.value;
      final timeStr = time != null ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}' : '--:--';

      return InkWell(
        onTap: () => _pickTime(isStart),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                timeStr,
                style: TextStyle(fontSize: 13, fontWeight: time != null ? FontWeight.bold : FontWeight.normal, color: time != null ? Theme.of(context).colorScheme.onSurface : Colors.grey),
              ),
              Icon(EvaIcons.clockOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            ],
          ),
        ),
      );
    });
  }

  // --- COMPONENT UNTUK NUMBER FIELD ---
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
            hintText: "Default",
            hintStyle: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
            isDense: true,
            filled: true,
            fillColor: Colors.white,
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
