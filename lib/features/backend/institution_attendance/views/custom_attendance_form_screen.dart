import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_form_controller.dart';

class CustomAttendanceFormScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? existingSession;

  const CustomAttendanceFormScreen({super.key, this.existingSession});

  @override
  State<CustomAttendanceFormScreen> createState() => _CustomAttendanceFormScreenState();
}

class _CustomAttendanceFormScreenState extends State<CustomAttendanceFormScreen> {
  late CustomAttendanceFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CustomAttendanceFormController(
        context: context,
        existingSession: widget.existingSession,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<CustomAttendanceFormController>();
    super.dispose();
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initial = isEndDate
        ? (controller.selectedEndDate.value ??
              (controller.selectedDate.value ?? DateTime.now()).add(
                const Duration(days: 1),
              ))
        : (controller.selectedDate.value ?? DateTime.now());

    final firstDate = isEndDate ? (controller.selectedDate.value ?? DateTime(2020)) : DateTime(2020);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: Theme.of(context).primaryColor),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      if (isEndDate) {
        controller.selectedEndDate.value = picked;
      } else {
        controller.selectedDate.value = picked;
        if (controller.selectedEndDate.value != null && controller.selectedEndDate.value!.isBefore(picked)) {
          controller.selectedEndDate.value = picked;
        }
      }
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final initialTime = isStart ? (controller.startTime.value ?? const TimeOfDay(hour: 12, minute: 0)) : (controller.endTime.value ?? const TimeOfDay(hour: 13, minute: 0));

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: Theme.of(context).primaryColor),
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

  void _showOfficerPickerBottomSheet(
    BuildContext context, {
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    controller.officerSearchController.clear();
    controller.searchTeachersAndStaff('');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.72,
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Pilih Guru Pembimbing / Petugas Kegiatan",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "Guru yang ditugaskan dapat memindai kartu siswa & menampilkan QR kegiatan ini",
                            style: TextStyle(fontSize: 11, color: textSub),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: Icon(Remix.close_line, size: 18, color: textSub),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: TextField(
                    controller: controller.officerSearchController,
                    onChanged: controller.searchTeachersAndStaff,
                    style: TextStyle(fontSize: 12.5, color: textMain),
                    decoration: InputDecoration(
                      hintText: "Cari nama guru atau staf...",
                      hintStyle: TextStyle(fontSize: 12, color: textSub),
                      prefixIcon: Icon(
                        Remix.search_line,
                        size: 16,
                        color: textSub,
                      ),
                      filled: true,
                      fillColor: inputBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: primaryColor),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Obx(() {
                    if (controller.isFetchingTeachers.value) {
                      return const Center(child: LoadingAnimationWidget());
                    }
                    final list = controller.filteredTeachersAndStaff;
                    if (list.isEmpty) {
                      return Center(
                        child: Text(
                          "Tidak ada data guru atau staf ditemukan.",
                          style: TextStyle(fontSize: 12, color: textSub),
                        ),
                      );
                    }

                    return ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                      itemBuilder: (context, idx) {
                        final user = list[idx];
                        final uid = user.id ?? '';
                        return Obx(() {
                          final isSelected = controller.selectedOfficerIds.contains(uid);
                          final roleLabel = (user.role ?? '').toLowerCase() == 'staff' ? 'Staf' : 'Guru';

                          return InkWell(
                            onTap: () => controller.toggleOfficerSelection(user),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 9,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSelected ? primaryColor.withOpacity(0.12) : inputBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected ? primaryColor.withOpacity(0.4) : borderColor,
                                      ),
                                    ),
                                    child: Text(
                                      (user.name ?? 'G').trim().substring(0, 1).toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected ? primaryColor : textSub,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user.name ?? 'Tanpa Nama',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                            color: textMain,
                                          ),
                                        ),
                                        Text(
                                          roleLabel,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: textSub,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                    size: 18,
                                    color: isSelected ? primaryColor : textSub.withOpacity(0.4),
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
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () => Navigator.pop(sheetCtx),
                    child: Obx(
                      () => Text(
                        controller.selectedOfficerIds.isEmpty ? "Selesai (Semua Guru Dapat Mengakses)" : "Selesai (${controller.selectedOfficerIds.length} Petugas Dipilih)",
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cleanInputField(
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? hint,
    required Color textSub,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 42 : null,
          child: TextFormField(
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate("enter_placeholder")} $title...',
              borderRadius: 8,
              bgColor: inputBg,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : const Color(0xFF1E293B);
    final Color textSub = isDark ? Colors.white70 : const Color(0xFF64748B);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.07) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF8FAFC);

    final isEdit = widget.existingSession != null;

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Form ────────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Remix.calendar_check_line,
                  color: primaryColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit
                          ? AppHelper.translate("edit_event")
                          : AppHelper.translate(
                              "create_event_attendance_session",
                            ),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate("create_special_attendance_session"),
                      style: TextStyle(fontSize: 11.5, color: textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Template Cepat (Quick Preset) saat Buat Baru ───────────────────
          if (!isEdit) ...[
            const SizedBox(height: 18),
            Text(
              AppHelper.translate("quick_activity_presets"),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: textSub,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildPresetChip(
                    label: AppHelper.translate("preset_dzuhur_prayer"),
                    icon: Remix.sparkling_line,
                    color: const Color(0xFF10B981),
                    onTap: () => controller.applyPreset('dzuhur'),
                  ),
                  const SizedBox(width: 8),
                  _buildPresetChip(
                    label: AppHelper.translate("preset_dhuha_prayer"),
                    icon: Remix.sun_line,
                    color: const Color(0xFF0EA5E9),
                    onTap: () => controller.applyPreset('dhuha'),
                  ),
                  const SizedBox(width: 8),
                  _buildPresetChip(
                    label: AppHelper.translate("preset_morning_assembly"),
                    icon: Remix.flag_line,
                    color: const Color(0xFF3B82F6),
                    onTap: () => controller.applyPreset('morning_assembly'),
                  ),
                  const SizedBox(width: 8),
                  _buildPresetChip(
                    label: AppHelper.translate("extracurricular_club"),
                    icon: Remix.medal_line,
                    color: const Color(0xFF8B5CF6),
                    onTap: () => controller.applyPreset('extracurricular'),
                  ),
                  const SizedBox(width: 8),
                  _buildPresetChip(
                    label: AppHelper.translate("special_event_seminar"),
                    icon: Remix.calendar_event_line,
                    color: const Color(0xFF6366F1),
                    onTap: () => controller.applyPreset('seminar'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Kategori Kegiatan ──────────────────────────────────────────────
          Text(
            AppHelper.translate("activity_category"),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final cat = controller.selectedCategory.value;
            final categories = [
              {
                'id': 'prayer',
                'label': AppHelper.translate("prayer_worship"),
                'icon': Remix.sparkling_line,
                'color': const Color(0xFF10B981),
              },
              {
                'id': 'routine',
                'label': AppHelper.translate("daily_habit_routine"),
                'icon': Remix.sun_line,
                'color': const Color(0xFF3B82F6),
              },
              {
                'id': 'extracurricular',
                'label': AppHelper.translate("extracurricular_club"),
                'icon': Remix.medal_line,
                'color': const Color(0xFF8B5CF6),
              },
              {
                'id': 'event',
                'label': AppHelper.translate("special_event_seminar"),
                'icon': Remix.calendar_event_line,
                'color': const Color(0xFF6366F1),
              },
            ];

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((item) {
                final id = item['id'] as String;
                final label = item['label'] as String;
                final icon = item['icon'] as IconData;
                final color = item['color'] as Color;
                final isSelected = cat == id;

                return InkWell(
                  onTap: () => controller.selectedCategory.value = id,
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? color.withOpacity(0.1) : inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? color.withOpacity(0.4) : borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 14,
                          color: isSelected ? color : textSub,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? color : textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          }),

          const SizedBox(height: 16),
          _cleanInputField(
            AppHelper.translate("event_title"),
            controller.titleController,
            hint: AppHelper.translate("example_seminar"),
            textSub: textSub,
            inputBg: inputBg,
          ),
          const SizedBox(height: 14),
          _cleanInputField(
            AppHelper.translate("short_description"),
            controller.descriptionController,
            maxLines: 2,
            hint: AppHelper.translate("event_description_hint"),
            textSub: textSub,
            inputBg: inputBg,
          ),

          const SizedBox(height: 18),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Frekuensi Jadwal (Satu Tanggal | Rentang Tanggal | Jadwal Rutin) ──
          Text(
            AppHelper.translate("schedule_frequency"),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final currentType = controller.scheduleType.value;
            final scheduleOptions = [
              (
                id: 'single',
                title: AppHelper.translate("one_time_date"),
                subtitle: "1 hari pelaksanaan",
                icon: Remix.calendar_event_line,
              ),
              (
                id: 'date_range',
                title: "Rentang Tanggal",
                subtitle: "Beberapa hari berturut",
                icon: Remix.calendar_2_line,
              ),
              (
                id: 'recurring',
                title: AppHelper.translate("recurring_schedule"),
                subtitle: "Berulang tiap minggu",
                icon: Remix.repeat_line,
              ),
            ];

            if (isMobile) {
              return Column(
                children: scheduleOptions.map((opt) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildModeSelectorTile(
                      title: opt.title,
                      subtitle: opt.subtitle,
                      icon: opt.icon,
                      isSelected: currentType == opt.id,
                      primaryColor: primaryColor,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                      onTap: () => controller.setScheduleType(opt.id),
                    ),
                  );
                }).toList(),
              );
            }

            return Row(
              children: scheduleOptions.map((opt) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: opt.id != 'recurring' ? 8 : 0,
                    ),
                    child: _buildModeSelectorTile(
                      title: opt.title,
                      subtitle: opt.subtitle,
                      icon: opt.icon,
                      isSelected: currentType == opt.id,
                      primaryColor: primaryColor,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                      onTap: () => controller.setScheduleType(opt.id),
                    ),
                  ),
                );
              }).toList(),
            );
          }),

          const SizedBox(height: 14),

          // Pilihan Tanggal / Rentang Tanggal / Hari Aktif
          Obx(() {
            final mode = controller.scheduleType.value;

            if (mode == 'single') {
              return _buildDateField(
                label: AppHelper.translate("event_date"),
                dateValue: controller.selectedDate.value,
                onTap: () => _pickDate(isEndDate: false),
                inputBg: inputBg,
                borderColor: borderColor,
                textMain: textMain,
                textSub: textSub,
              );
            }

            if (mode == 'date_range') {
              return Row(
                children: [
                  Expanded(
                    child: _buildDateField(
                      label: AppHelper.translate("start_date"),
                      dateValue: controller.selectedDate.value,
                      onTap: () => _pickDate(isEndDate: false),
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDateField(
                      label: AppHelper.translate("end_date"),
                      dateValue: controller.selectedEndDate.value,
                      onTap: () => _pickDate(isEndDate: true),
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("select_active_days"),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: CustomAttendanceFormController.weekDaysList.map((
                    day,
                  ) {
                    final dayId = day['id']!;
                    final label = AppHelper.translate(day['labelKey']!);
                    final displayLabel = label == day['labelKey'] ? day['fallback']! : label;
                    final isSelected = controller.recurringDays.contains(dayId);

                    return InkWell(
                      onTap: () => controller.toggleRecurringDay(dayId),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryColor.withOpacity(0.12) : inputBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
                          ),
                        ),
                        child: Text(
                          displayLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? primaryColor : textSub,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          }),

          const SizedBox(height: 14),

          // Jam Mulai & Jam Selesai
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("start_time"),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(
                      isStart: true,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("end_time"),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textSub,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(
                      isStart: false,
                      inputBg: inputBg,
                      borderColor: borderColor,
                      textMain: textMain,
                      textSub: textSub,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Guru Pembimbing / Petugas Absen Kegiatan (Terpisah dari Harian) ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Guru Pembimbing / Petugas Kegiatan",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Tentukan guru ekskul, pembina, atau petugas musholla yang mengelola absensi kegiatan ini",
                      style: TextStyle(fontSize: 10.5, color: textSub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showOfficerPickerBottomSheet(
                  context,
                  primaryColor: primaryColor,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                  inputBg: inputBg,
                ),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: primaryColor.withOpacity(0.28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.user_add_line, size: 13.5, color: primaryColor),
                      const SizedBox(width: 5),
                      Text(
                        "Pilih Guru",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Obx(() {
            if (controller.selectedOfficerIds.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Remix.team_line, size: 15, color: textSub),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Semua Guru / Staf dapat memindai (Ketuk 'Pilih Guru' untuk membatasi ke pembimbing tertentu)",
                        style: TextStyle(fontSize: 11, color: textSub),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: controller.selectedOfficerIds.map((uid) {
                final name = controller.selectedOfficerNamesMap[uid] ?? 'Guru Pembimbing';
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: primaryColor.withOpacity(0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.user_star_line,
                        size: 12.5,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(width: 5),
                      InkWell(
                        onTap: () => controller.removeOfficerById(uid),
                        child: Icon(
                          Remix.close_line,
                          size: 13.5,
                          color: textSub,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          }),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Remix.shield_user_line, size: 15, color: primaryColor),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Izinkan Guru Pembimbing Ubah Status & Rekap",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      Text(
                        "Guru yang ditugaskan dapat mengatur status dispensasi/rekap pada kegiatan ini",
                        style: TextStyle(fontSize: 10.5, color: textSub),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 24,
                  child: Transform.scale(
                    scale: 0.76,
                    child: Obx(
                      () => Switch(
                        value: controller.allowOfficerStatusOverride.value,
                        onChanged: (v) => controller.allowOfficerStatusOverride.value = v,
                        activeColor: Colors.white,
                        activeTrackColor: primaryColor,
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: Theme.of(
                          context,
                        ).dividerColor.withOpacity(0.18),
                        trackOutlineColor: WidgetStateProperty.all(
                          Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Metode Scan QR & Mode Check-Out ────────────────────────────────
          _buildDropdownField(
            AppHelper.translate("qr_scan_method"),
            controller.scanMethod,
            [
              DropdownMenuItem(
                value: 'both',
                child: Text(AppHelper.translate("scan_method_both")),
              ),
              DropdownMenuItem(
                value: 'student_scan',
                child: Text(AppHelper.translate("scan_method_student_only")),
              ),
              DropdownMenuItem(
                value: 'teacher_scan',
                child: Text(AppHelper.translate("scan_method_teacher_only")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),
          const SizedBox(height: 12),

          // Toggle Wajib Scan Keluar / Selesai (Matikan untuk Sholat Musholla / 1x Scan)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.arrow_left_right_line,
                  size: 16,
                  color: primaryColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("require_check_out_scan"),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        AppHelper.translate("require_check_out_scan_desc"),
                        style: TextStyle(fontSize: 10.5, color: textSub),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 24,
                  child: Transform.scale(
                    scale: 0.78,
                    child: Obx(
                      () => Switch(
                        value: controller.requireCheckOut.value,
                        onChanged: (val) => controller.requireCheckOut.value = val,
                        activeColor: Colors.white,
                        activeTrackColor: primaryColor,
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: Theme.of(
                          context,
                        ).dividerColor.withOpacity(0.18),
                        trackOutlineColor: WidgetStateProperty.all(
                          Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ── Target Peserta & Pilihan Kelas ─────────────────────────────────
          _buildDropdownField(
            AppHelper.translate("target_participants"),
            controller.selectedParticipant,
            [
              DropdownMenuItem(
                value: 'all',
                child: Text(AppHelper.translate("everyone_label")),
              ),
              DropdownMenuItem(
                value: 'teacher',
                child: Text(AppHelper.translate("only_teachers")),
              ),
              DropdownMenuItem(
                value: 'student',
                child: Text(AppHelper.translate("only_students")),
              ),
              DropdownMenuItem(
                value: 'selected_groups',
                child: Text(AppHelper.translate("specific_class")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),

          Obx(() {
            if (controller.selectedParticipant.value != 'selected_groups') {
              return const SizedBox.shrink();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate("select_involved_classes"),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
                const SizedBox(height: 8),
                if (controller.isFetchingClasses.value)
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: LoadingAnimationWidget(),
                    ),
                  )
                else if (controller.availableClasses.isEmpty)
                  Text(
                    AppHelper.translate("no_classes_available"),
                    style: TextStyle(fontSize: 11.5, color: textSub),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: controller.availableClasses.map((cls) {
                      final isSelected = controller.selectedClassIds.contains(
                        cls['id'],
                      );
                      return InkWell(
                        onTap: () {
                          if (isSelected) {
                            controller.selectedClassIds.remove(cls['id']);
                          } else {
                            controller.selectedClassIds.add(cls['id']);
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withOpacity(0.12) : inputBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? primaryColor.withOpacity(0.45) : borderColor,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSelected ? Remix.check_line : Remix.add_line,
                                size: 13,
                                color: isSelected ? primaryColor : textSub,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                cls['name'] ?? '',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected ? primaryColor : textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            );
          }),

          const SizedBox(height: 18),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Toleransi Waktu Kegiatan ───────────────────────────────────────
          Text(
            AppHelper.translate("special_event_time_tolerance"),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            AppHelper.translate("leave_blank_for_daily_hours"),
            style: TextStyle(fontSize: 11, color: textSub),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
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
                      size: 16,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      AppHelper.translate("check_in_tolerance"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF10B981),
                        fontSize: 12,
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
                        controller.checkInEarlyToleranceCtrl,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textSub: textSub,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildNumberField(
                        AppHelper.translate("late_boundary"),
                        controller.checkInLateToleranceCtrl,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textSub: textSub,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Tampilkan Toleransi Check-Out hanya jika requireCheckOut == true
          Obx(() {
            if (!controller.requireCheckOut.value) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF43F5E).withOpacity(0.04),
                  borderRadius: BorderRadius.circular(10),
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
                          size: 16,
                          color: Color(0xFFF43F5E),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          AppHelper.translate("check_out_tolerance"),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFF43F5E),
                            fontSize: 12,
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
                            controller.checkOutEarlyToleranceCtrl,
                            inputBg: inputBg,
                            borderColor: borderColor,
                            textSub: textSub,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildNumberField(
                            AppHelper.translate("machine_deadline"),
                            controller.checkOutLateToleranceCtrl,
                            inputBg: inputBg,
                            borderColor: borderColor,
                            textSub: textSub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          if (widget.existingSession != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("close_attendance_session"),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate(
                            "student_cannot_attend_if_enabled",
                          ),
                          style: TextStyle(fontSize: 10.5, color: textSub),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 24,
                    child: Transform.scale(
                      scale: 0.78,
                      child: Obx(
                        () => Switch(
                          value: controller.isClose.value,
                          onChanged: (val) => controller.isClose.value = val,
                          activeColor: Colors.white,
                          activeTrackColor: Colors.red.withOpacity(0.8),
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: Theme.of(
                            context,
                          ).dividerColor.withOpacity(0.15),
                          trackOutlineColor: WidgetStateProperty.all(
                            Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: Obx(
              () => DynamicButton(
                onTap: controller.isSaving.value ? null : () => controller.saveSession(),
                backgroundColor: primaryColor,
                hoverColor: primaryColor.withOpacity(0.85),
                borderRadius: BorderRadius.circular(10),
                isLoading: controller.isSaving.value,
                builder: (isHovered) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isEdit ? AppHelper.translate("update_event_session") : AppHelper.translate("save_event_session"),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Remix.check_line,
                        color: Colors.white,
                        size: 16,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEdit ? AppHelper.translate("edit_event") : AppHelper.translate("create_event_attendance_session"),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: textMain,
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 28 : 20).copyWith(
                  bottom: MediaQuery.of(context).padding.bottom + 36,
                ),
                child: bodyContent(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateField({
    required String label,
    required DateTime? dateValue,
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
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    dateValue != null ? DateFormat('dd MMM yyyy').format(dateValue) : AppHelper.translate("select_date"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: dateValue != null ? textMain : textSub,
                    ),
                  ),
                ),
                Icon(Remix.calendar_line, size: 15, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresetChip({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSelectorTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required Color primaryColor,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.08) : inputBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? primaryColor.withOpacity(0.4) : borderColor,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? primaryColor : textSub,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? primaryColor : textMain,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: textSub),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownField(
    String label,
    RxString rxValue,
    List<DropdownMenuItem<String>> items, {
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(
          () => Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: rxValue.value,
                isExpanded: true,
                icon: Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: textMain,
                ),
                dropdownColor: Theme.of(context).cardColor,
                items: items,
                onChanged: (val) {
                  if (val != null) {
                    rxValue.value = val;
                    if (val != 'selected_groups') {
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

  Widget _buildTimeTrigger({
    required bool isStart,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final time = isStart ? controller.startTime.value : controller.endTime.value;
      final timeStr = time != null ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}' : '--:--';

      return InkWell(
        onTap: () => _pickTime(isStart),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: time != null ? FontWeight.w600 : FontWeight.normal,
                  color: time != null ? textMain : textSub,
                ),
              ),
              Icon(Remix.time_line, size: 15, color: textSub),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildNumberField(
    String label,
    TextEditingController ctrl, {
    required Color inputBg,
    required Color borderColor,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 40,
          child: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppDecoration.inputTextStyle(context),
            decoration:
                AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate("default_label"),
                  borderRadius: 8,
                  bgColor: inputBg,
                ).copyWith(
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: Text(
                      AppHelper.translate("min_label"),
                      style: TextStyle(
                        color: textSub,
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
        ),
      ],
    );
  }
}
