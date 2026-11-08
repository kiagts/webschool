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
    if (Get.isRegistered<CustomAttendanceFormController>()) {
      Get.delete<CustomAttendanceFormController>();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initial = isEndDate ? (controller.selectedEndDate.value ?? controller.selectedDate.value ?? DateTime.now()) : (controller.selectedDate.value ?? DateTime.now());

    final firstDate = isEndDate ? (controller.selectedDate.value ?? DateTime(2020)) : DateTime(2020);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(2032),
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
        controller.selectedEndDate.value = picked;
      } else {
        controller.selectedDate.value = picked;
        if (controller.isDateRange && controller.selectedEndDate.value != null && controller.selectedEndDate.value!.isBefore(picked)) {
          controller.selectedEndDate.value = picked.add(
            const Duration(days: 1),
          );
        }
      }
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final initial = isStart ? (controller.startTime.value ?? const TimeOfDay(hour: 7, minute: 30)) : (controller.endTime.value ?? const TimeOfDay(hour: 12, minute: 30));

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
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
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalCtx).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: Theme.of(modalCtx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(modalCtx).dividerColor.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('select_supervising_teacher_officer'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate('selected_teacher_can_scan_and_recap_desc'),
                            style: TextStyle(fontSize: 11, color: textSub),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.close_line, size: 20),
                      onPressed: () => Navigator.pop(modalCtx),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: controller.officerSearchController,
                    onChanged: controller.searchTeachersAndStaff,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('search_teacher_or_staff_hint'),
                      hintStyle: TextStyle(fontSize: 11.5, color: textSub),
                      prefixIcon: Icon(
                        Remix.search_line,
                        size: 15,
                        color: textSub,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: inputBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: borderColor),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Obx(() {
                  if (controller.isFetchingTeachers.value) {
                    return const Center(child: LoadingAnimationWidget());
                  }
                  final list = controller.filteredTeachersAndStaff;
                  if (list.isEmpty) {
                    return Center(
                      child: Text(
                        AppHelper.translate("no_data_found"),
                        style: TextStyle(fontSize: 12, color: textSub),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 6,
                    ),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (_, idx) {
                      final user = list[idx];
                      final uid = user.id ?? '';
                      return Obx(() {
                        final isSelected = controller.selectedOfficerIds.contains(uid);
                        return InkWell(
                          onTap: () => controller.toggleOfficerSelection(user),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 4,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                  size: 17,
                                  color: isSelected ? primaryColor : textSub,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.name ?? '-',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                          color: textMain,
                                        ),
                                      ),
                                      if ((user.email ?? '').isNotEmpty)
                                        Text(
                                          user.email!,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: textSub,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    (user.role ?? 'teacher').toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      color: primaryColor,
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
              Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  8,
                  18,
                  MediaQuery.of(modalCtx).padding.bottom + 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(modalCtx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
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

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final isEdit = widget.existingSession != null;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color scaffoldBg = isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final Color inputBg = isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSub = isDark ? Colors.white60 : const Color(0xFF64748B);
    const Color roseColor = Color(0xFFEC4899);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Template Cepat untuk Kegiatan Baru ──────────────────────────────
          if (!isEdit) ...[
            Text(
              AppHelper.translate("quick_activity_templates"),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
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
                    color: const Color(0xFFF59E0B),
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
                    color: primaryColor,
                    onTap: () => controller.applyPreset('seminar'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: borderColor, height: 1),
            const SizedBox(height: 16),
          ],

          // ── Kategori Kegiatan ──────────────────────────────────────────────
          _buildDropdownField(
            AppHelper.translate("activity_category"),
            controller.selectedCategory,
            [
              DropdownMenuItem(
                value: 'prayer',
                child: Text(AppHelper.translate("prayer_worship")),
              ),
              DropdownMenuItem(
                value: 'routine',
                child: Text(AppHelper.translate("daily_habit_routine")),
              ),
              DropdownMenuItem(
                value: 'extracurricular',
                child: Text(AppHelper.translate("extracurricular_club")),
              ),
              DropdownMenuItem(
                value: 'event',
                child: Text(AppHelper.translate("special_event_seminar")),
              ),
            ],
            textSub: textSub,
            inputBg: inputBg,
            borderColor: borderColor,
            textMain: textMain,
          ),
          const SizedBox(height: 14),

          // ── Judul & Deskripsi ──────────────────────────────────────────────
          Text(
            AppHelper.translate("event_title"),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 42,
            child: TextField(
              controller: controller.titleController,
              style: AppDecoration.inputTextStyle(context),
              decoration: AppDecoration.customInputDecoration(
                context,
                hintText: AppHelper.translate("event_title_hint"),
                borderRadius: 8,
                bgColor: inputBg,
              ),
            ),
          ),
          const SizedBox(height: 14),

          Text(
            AppHelper.translate("description_optional"),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller.descriptionController,
            maxLines: 2,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate("event_desc_hint"),
              borderRadius: 8,
              bgColor: inputBg,
            ),
          ),

          const SizedBox(height: 18),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 18),

          // ── Frekuensi Jadwal (3 Mode: 1 Tanggal, Rentang Tanggal, Rutin Mingguan) ──
          Row(
            children: [
              Expanded(
                child: Text(
                  AppHelper.translate("schedule_frequency"),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
              ),
              if (isEdit)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.lock_2_line,
                        size: 11,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('schedule_type_locked'),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.amber.shade300 : Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Obx(() {
            final currentType = controller.scheduleType.value;
            return Opacity(
              opacity: isEdit ? 0.65 : 1.0,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildModeSelectorTile(
                          title: AppHelper.translate("one_time_event"),
                          subtitle: AppHelper.translate("single_date_event_desc"),
                          icon: Remix.calendar_check_line,
                          isSelected: currentType == 'single',
                          primaryColor: primaryColor,
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                          onTap: () => controller.setScheduleType('single'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildModeSelectorTile(
                          title: AppHelper.translate("date_range"),
                          subtitle: AppHelper.translate("multi_day_event_desc"),
                          icon: Remix.calendar_2_line,
                          isSelected: currentType == 'date_range',
                          primaryColor: primaryColor,
                          inputBg: inputBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                          onTap: () => controller.setScheduleType('date_range'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildModeSelectorTile(
                    title: AppHelper.translate("recurring_schedule"),
                    subtitle: AppHelper.translate("recurring_schedule_desc"),
                    icon: Remix.repeat_line,
                    isSelected: currentType == 'recurring',
                    primaryColor: primaryColor,
                    inputBg: inputBg,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                    onTap: () => controller.setScheduleType('recurring'),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 14),

          // Pilih Tanggal (Single), Rentang Tanggal (Date Range), atau Hari Aktif (Recurring)
          Obx(() {
            final currentType = controller.scheduleType.value;
            if (currentType == 'single') {
              return _buildDateField(
                label: AppHelper.translate("execution_date"),
                dateValue: controller.selectedDate.value,
                onTap: () => _pickDate(isEndDate: false),
                inputBg: inputBg,
                borderColor: borderColor,
                textMain: textMain,
                textSub: textSub,
              );
            }

            if (currentType == 'date_range') {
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
                      AppHelper.translate('supervising_teacher_event_officer'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate('supervising_teacher_event_officer_desc'),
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
                        AppHelper.translate('select_teacher'),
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
                        AppHelper.translate('all_teachers_staff_can_scan_hint'),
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
                final name = controller.selectedOfficerNamesMap[uid] ?? AppHelper.translate('supervising_teacher');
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
                        AppHelper.translate('allow_officer_change_status_and_recap'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      Text(
                        AppHelper.translate('allow_officer_change_status_and_recap_desc'),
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
                      final String clsId = cls['id']?.toString() ?? '';
                      final isSelected = controller.selectedClassIds.contains(
                        clsId,
                      );
                      return InkWell(
                        onTap: () => controller.toggleTargetClassSelection(clsId),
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

          // ── Pengaturan Perizinan Kegiatan & Izin Haid (Khusus Custom Attendance) ──
          Obx(() {
            if (controller.selectedParticipant.value == 'teacher') {
              return const SizedBox.shrink();
            }

            final bool isPermEnabled = controller.enableCustomPermission.value;
            final bool isMenstruationEnabled = controller.enableMenstruationPermit.value;
            final bool isSyncInstEnabled = controller.syncInstitutionPermission.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isPermEnabled ? primaryColor.withOpacity(0.04) : inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isPermEnabled ? primaryColor.withOpacity(0.28) : borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Remix.file_shield_2_line,
                              size: 16,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('custom_activity_permission_and_sync_title'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  AppHelper.translate('custom_activity_permission_and_sync_desc'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 24,
                            child: Transform.scale(
                              scale: 0.78,
                              child: Switch(
                                value: isPermEnabled,
                                onChanged: (val) => controller.enableCustomPermission.value = val,
                                activeColor: Colors.white,
                                activeTrackColor: primaryColor,
                                inactiveThumbColor: Colors.white,
                                inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.18),
                                trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isPermEnabled) ...[
                        const SizedBox(height: 12),
                        Divider(color: borderColor, height: 1),
                        const SizedBox(height: 10),

                        // Opsi 1: Sinkronisasi Perizinan Institusi (Harian & Per-Jam)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Icon(Remix.links_line, size: 15, color: primaryColor),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('sync_school_daily_and_slot_permission_title'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: textMain,
                                      ),
                                    ),
                                    Text(
                                      AppHelper.translate('sync_school_daily_and_slot_permission_desc'),
                                      style: TextStyle(fontSize: 10, color: textSub),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: 22,
                                child: Transform.scale(
                                  scale: 0.74,
                                  child: Switch(
                                    value: isSyncInstEnabled,
                                    onChanged: (val) => controller.syncInstitutionPermission.value = val,
                                    activeColor: Colors.white,
                                    activeTrackColor: primaryColor,
                                    inactiveThumbColor: Colors.white,
                                    inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.18),
                                    trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Opsi 2: Izin Haid / Halangan Ibadah (Khusus Sholat Dzuhur/Dhuha/Ibadah)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          decoration: BoxDecoration(
                            color: isMenstruationEnabled ? roseColor.withOpacity(0.06) : cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isMenstruationEnabled ? roseColor.withOpacity(0.35) : borderColor,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Remix.heart_pulse_line, size: 15, color: roseColor),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppHelper.translate('enable_menstruation_permit_title'),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: textMain,
                                          ),
                                        ),
                                        Text(
                                          AppHelper.translate('enable_menstruation_permit_desc'),
                                          style: TextStyle(fontSize: 10, color: textSub),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    height: 22,
                                    child: Transform.scale(
                                      scale: 0.74,
                                      child: Switch(
                                        value: isMenstruationEnabled,
                                        onChanged: (val) => controller.enableMenstruationPermit.value = val,
                                        activeColor: Colors.white,
                                        activeTrackColor: roseColor,
                                        inactiveThumbColor: Colors.white,
                                        inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.18),
                                        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (isMenstruationEnabled) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AppHelper.translate('default_menstruation_duration_days_label'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: textMain,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 90,
                                      height: 34,
                                      child: TextField(
                                        controller: controller.defaultMenstruationDaysCtrl,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: textMain,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: "7",
                                          suffixText: AppHelper.translate('days_label'),
                                          suffixStyle: TextStyle(fontSize: 10, color: textSub),
                                          filled: true,
                                          fillColor: cardBg,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(7),
                                            borderSide: BorderSide(color: borderColor),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(7),
                                            borderSide: BorderSide(color: borderColor),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }),

          // ── Verifikasi Wajah (Face Recognition) Mandiri per Kegiatan & per Kelas ──
          Obx(() {
            if (controller.selectedParticipant.value == 'teacher') {
              return const SizedBox.shrink();
            }

            final bool isFacialActive = controller.enableFacial.value;
            final String targetMode = controller.facialTargetMode.value;
            final List<Map<String, dynamic>> facialClassPool = controller.availableFacialClasses;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isFacialActive ? primaryColor.withOpacity(0.05) : inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isFacialActive ? primaryColor.withOpacity(0.32) : borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Remix.emotion_happy_line,
                              size: 16,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('event_facial_recognition_title'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  AppHelper.translate('event_facial_recognition_desc'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 24,
                            child: Transform.scale(
                              scale: 0.78,
                              child: Switch(
                                value: isFacialActive,
                                onChanged: (val) => controller.enableFacial.value = val,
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
                        ],
                      ),
                      if (isFacialActive) ...[
                        const SizedBox(height: 12),
                        Divider(color: borderColor, height: 1),
                        const SizedBox(height: 12),
                        Text(
                          AppHelper.translate('facial_verification_class_scope'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _buildModeSelectorTile(
                                title: AppHelper.translate("all_participating_classes"),
                                subtitle: AppHelper.translate("all_event_participant_students"),
                                icon: Remix.team_line,
                                isSelected: targetMode == 'all',
                                primaryColor: primaryColor,
                                inputBg: cardBg,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                                onTap: () {
                                  controller.facialTargetMode.value = 'all';
                                  controller.facialEnabledClassIds.clear();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildModeSelectorTile(
                                title: AppHelper.translate("select_specific_classes"),
                                subtitle: AppHelper.translate("only_selected_classes"),
                                icon: Remix.community_line,
                                isSelected: targetMode == 'selected',
                                primaryColor: primaryColor,
                                inputBg: cardBg,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                                onTap: () => controller.facialTargetMode.value = 'selected',
                              ),
                            ),
                          ],
                        ),
                        if (targetMode == 'selected') ...[
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "${AppHelper.translate('select_classes')} (${controller.facialEnabledClassIds.length} ${AppHelper.translate('selected')})",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textSub,
                                ),
                              ),
                              Row(
                                children: [
                                  InkWell(
                                    onTap: controller.selectAllFacialClasses,
                                    child: Text(
                                      AppHelper.translate('select_all'),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    onTap: controller.clearFacialClasses,
                                    child: Text(
                                      AppHelper.translate('reset'),
                                      style: TextStyle(
                                        fontSize: 10.5,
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
                          if (facialClassPool.isEmpty)
                            Text(
                              controller.selectedParticipant.value == 'selected_groups' ? AppHelper.translate('select_participating_classes_above_first') : AppHelper.translate("no_classes_available"),
                              style: TextStyle(fontSize: 11, color: textSub),
                            )
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: facialClassPool.map((cls) {
                                final String cId = cls['id']?.toString() ?? '';
                                final bool isSelected = controller.facialEnabledClassIds.contains(cId);
                                return InkWell(
                                  onTap: () => controller.toggleFacialClassSelection(cId),
                                  borderRadius: BorderRadius.circular(8),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected ? primaryColor.withOpacity(0.14) : cardBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected ? primaryColor.withOpacity(0.5) : borderColor,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isSelected ? Remix.checkbox_circle_fill : Remix.add_line,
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
                      ],
                    ],
                  ),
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
