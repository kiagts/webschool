import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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

  Widget _futuristicInputField(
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
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: TextFormField(
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? 'Masukkan $title...',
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
    // === THEME ADAPTATION VARIABLES (Gaya StudyProgramForm) ===
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.05 : 0.15);

    final isEdit = widget.existingCase != null;

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === HEADER FORM ===
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFF9AC53).withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Remix.calendar_event_line, color: Color(0xFFF9AC53), size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? AppHelper.translate("edit_special_case") : "Tambah Special Case",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(
                      AppHelper.translate("manage_holidays_special_leaves"),
                      style: TextStyle(fontSize: 12, color: textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // === INFORMASI UMUM ===
          _futuristicInputField("Judul Kasus / Acara", controller.titleController, hint: AppHelper.translate("example_national_holiday"), textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 16),
          _futuristicInputField(AppHelper.translate("short_description"), controller.descriptionController, maxLines: 3, hint: "Jelaskan alasan pengecualian jadwal ini...", textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 16),

          // Tanggal Acara
          Text(
            AppHelper.translate("event_date"),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
          ),
          const SizedBox(height: 6),
          Obx(
            () => InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      controller.selectedDate.value != null ? DateFormat('EEEE, dd MMMM yyyy').format(controller.selectedDate.value!) : "Pilih Tanggal",
                      style: TextStyle(
                        fontSize: 13,
                        color: controller.selectedDate.value != null ? textMain : textSub,
                      ),
                    ),
                    Icon(Remix.calendar_line, size: 18, color: textSub),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 24),

          // === ATURAN & WAKTU ===
          Row(
            children: [
              Expanded(
                child: _buildDropdownField(
                  "Tipe Pengecualian",
                  controller.selectedType,
                  [
                    DropdownMenuItem(value: 'holiday', child: Text(AppHelper.translate("holiday_label"))),
                    DropdownMenuItem(value: 'early_dismissal', child: Text(AppHelper.translate("early_leave"))),
                    DropdownMenuItem(value: 'late_start', child: Text(AppHelper.translate("late_arrival"))),
                    DropdownMenuItem(value: 'special_hours', child: Text(AppHelper.translate("special_hours"))),
                    DropdownMenuItem(value: 'other', child: Text(AppHelper.translate("others_label"))),
                  ],
                  textSub: textSub,
                  inputBg: inputBg,
                  borderColor: borderColor,
                  textMain: textMain,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDropdownField(
                  "Target Peserta",
                  controller.selectedParticipant,
                  [
                    DropdownMenuItem(value: 'all', child: Text(AppHelper.translate("all_teachers_students"))),
                    DropdownMenuItem(value: 'teacher', child: Text(AppHelper.translate("only_teachers"))),
                    DropdownMenuItem(value: 'student', child: Text(AppHelper.translate("only_students"))),
                    DropdownMenuItem(value: 'classroom', child: Text(AppHelper.translate("specific_class"))),
                  ],
                  textSub: textSub,
                  inputBg: inputBg,
                  borderColor: borderColor,
                  textMain: textMain,
                ),
              ),
            ],
          ),

          // PILIH KELAS
          Obx(() {
            if (controller.selectedParticipant.value != 'classroom') return const SizedBox.shrink();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("select_class"),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
                ),
                const SizedBox(height: 8),
                if (controller.isFetchingClasses.value)
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(height: 20, width: 20, child: LoadingAnimationWidget()),
                  )
                else if (controller.availableClasses.isEmpty)
                  Text(AppHelper.translate("no_classes_available"), style: TextStyle(fontSize: 12, color: textSub))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: controller.availableClasses.map((cls) {
                      final isSelected = controller.selectedClassIds.contains(cls['id']);
                      return InkWell(
                        onTap: () {
                          if (isSelected) {
                            controller.selectedClassIds.remove(cls['id']);
                          } else {
                            controller.selectedClassIds.add(cls['id']);
                          }
                        },
                        borderRadius: BorderRadius.circular(30),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor : inputBg,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: isSelected ? primaryColor : borderColor, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isSelected ? Remix.check_line : Remix.add_line, size: 14, color: isSelected ? Colors.white : textSub),
                              const SizedBox(width: 6),
                              Text(
                                cls['name'] ?? '',
                                style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : textSub),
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

          const SizedBox(height: 16),

          // JAM MASUK & PULANG
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("check_in_time_optional"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(isStart: true, inputBg: inputBg, borderColor: borderColor, textMain: textMain, textSub: textSub),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("check_out_time_optional"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
                    ),
                    const SizedBox(height: 6),
                    _buildTimeTrigger(isStart: false, inputBg: inputBg, borderColor: borderColor, textMain: textMain, textSub: textSub),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 24),

          // === TOLERANSI KHUSUS (OVERRIDE) ===
          Text(
            AppHelper.translate("time_tolerance_exception"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textMain),
          ),
          const SizedBox(height: 2),
          Text(AppHelper.translate("leave_blank_for_master_settings"), style: TextStyle(fontSize: 11, color: textSub)),
          const SizedBox(height: 16),

          // Toleransi Absen Masuk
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
                    Expanded(
                      child: _buildNumberField(AppHelper.translate("open_initial_engine"), controller.checkInEarlyToleranceCtrl, inputBg: inputBg, borderColor: borderColor, textSub: textSub),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildNumberField(AppHelper.translate("late_boundary"), controller.checkInLateToleranceCtrl, inputBg: inputBg, borderColor: borderColor, textSub: textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Toleransi Absen Pulang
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
                    Expanded(
                      child: _buildNumberField(AppHelper.translate("early_leave_boundary"), controller.checkOutEarlyToleranceCtrl, inputBg: inputBg, borderColor: borderColor, textSub: textSub),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildNumberField(AppHelper.translate("machine_deadline"), controller.checkOutLateToleranceCtrl, inputBg: inputBg, borderColor: borderColor, textSub: textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ALLOW REGULAR ATTENDANCE SWITCH
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        AppHelper.translate("allow_daily_attendance"),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textMain),
                      ),
                      const SizedBox(height: 2),
                      Text(AppHelper.translate("regular_scanner_can_be_used"), style: TextStyle(fontSize: 11, color: textSub)),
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
                        activeTrackColor: primaryColor.withOpacity(0.8),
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

          const SizedBox(height: 40),

          // === ACTION BUTTON ===
          SizedBox(
            width: double.infinity,
            height: 45,
            child: Obx(
              () => DynamicButton(
                onTap: controller.isSaving.value ? null : () => controller.saveCase(),
                backgroundColor: primaryColor,
                hoverColor: primaryColor.withOpacity(0.85),
                borderRadius: BorderRadius.circular(8),
                isLoading: controller.isSaving.value,
                builder: (isHovered) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        (isEdit ? "Update Special Case" : "Simpan Special Case").toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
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
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          (isEdit ? AppHelper.translate("edit_special_case") : "Tambah Special Case").toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 40),
                child: bodyContent(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- HELPERS ---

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
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        Obx(
          () => Container(
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 14),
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
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: textMain),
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
          height: 45,
          padding: const EdgeInsets.symmetric(horizontal: 14),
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
                style: TextStyle(fontSize: 13, fontWeight: time != null ? FontWeight.w600 : FontWeight.normal, color: time != null ? textMain : textSub),
              ),
              Icon(Remix.time_line, size: 16, color: textSub),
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
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textSub),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 45,
          child: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppDecoration.inputTextStyle(context),
            decoration:
                AppDecoration.customInputDecoration(
                  context,
                  hintText: "Default",
                  borderRadius: 8,
                  bgColor: inputBg,
                ).copyWith(
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Text(
                      AppHelper.translate("min_label"),
                      style: TextStyle(color: textSub, fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                ),
          ),
        ),
      ],
    );
  }
}