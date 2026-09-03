import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:material_ui/material_ui.dart' as mui;

import '../controllers/online_exam_event_form_controller.dart';

class OnlineExamEventFormScreen extends StatefulWidget {
  final String? eventId;
  const OnlineExamEventFormScreen({super.key, this.eventId});

  @override
  State<OnlineExamEventFormScreen> createState() => _OnlineExamEventFormScreenState();
}

class _OnlineExamEventFormScreenState extends State<OnlineExamEventFormScreen> {
  late OnlineExamEventFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamEventFormController(context: context, eventId: widget.eventId),
      tag: 'exam_event_form_${widget.eventId ?? 'new'}',
    );
  }

  @override
  void dispose() {
    Get.delete<OnlineExamEventFormController>(tag: 'exam_event_form_${widget.eventId ?? 'new'}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // === THEME ADAPTATION VARIABLES ===
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    // Adaptive colors based on theme
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.05 : 0.15);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          (widget.eventId == null ? AppHelper.translate("create_event") : AppHelper.translate("edit_event_en")).toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 22),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // Max Width Wrapper 1000
          child: Container(
            height: double.infinity, // Full height layout ke bawah layar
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
              child: Stack(
                children: [
                  // --- SINGLE CHILD SCROLL VIEW BERADA DI DALAM CARD ---
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: Obx(() {
                      if (controller.isLoading.value) {
                        return const SizedBox.shrink(); // Ditangani oleh loading overlay di atas stack
                      }
                      return FormBuilder(
                        key: controller.formKey,
                        initialValue: controller.initialValues,
                        child: _buildContent(
                          isMobile: isMobile,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          textMain: textMain,
                          textSub: textSub,
                          borderColor: borderColor,
                          inputBg: inputBg,
                        ),
                      );
                    }),
                  ),

                  // Loading Overlay
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent({
    required bool isMobile,
    required bool isDark,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. GENERAL INFO SECTION
        _buildSectionHeader(AppHelper.translate("general_info"), AppHelper.translate("event_details_academic_config"), Remix.information_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),

        _buildTextField(
          name: 'title',
          label: AppHelper.translate("event_title"),
          hint: 'e.g. Final Exam Semester 1 2024',
          validators: [FormBuilderValidators.required()],
          textSub: textSub,
          inputBg: inputBg,
          borderColor: borderColor,
        ),
        const SizedBox(height: 16),

        _buildTextField(
          name: 'description',
          label: 'Description',
          hint: 'Instructions or details...',
          maxLines: 3,
          textSub: textSub,
          inputBg: inputBg,
          borderColor: borderColor,
        ),
        const SizedBox(height: 16),

        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: Obx(
                () => _buildDropdownWrapper(
                  label: AppHelper.translate("academic_year"),
                  textSub: textSub,
                  child: FormBuilderDropdown<String>(
                    name: 'running_year',
                    decoration: _cleanInputDecoration(hint: 'Select Year', inputBg: inputBg, borderColor: borderColor),
                    items: controller.runningYears.map((year) {
                      return mui.DropdownMenuItem<String>(
                        value: year,
                        child: Text(year, style: AppDecoration.inputTextStyle(context)),
                      );
                    }).toList(),
                    initialValue: controller.selectedYear.value,
                    onChanged: (value) => controller.selectedYear.value = value,
                    validator: FormBuilderValidators.required(errorText: 'Required'),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDropdownWrapper(
                label: 'Semester',
                textSub: textSub,
                child: DropdownSearchFieldWidget<String>(
                  hintText: 'Select',
                  selectedValue: controller.selectedSemester.value,
                  asyncItems: (filter) async => ['Ganjil', 'Genap', '1', '2'],
                  onChanged: (val) => controller.selectedSemester.value = val,
                  itemAsString: (item) => item,
                  compareFn: (item, selectedItem) => item == selectedItem,
                ),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDropdownWrapper(
                label: AppHelper.translate("event_type"),
                textSub: textSub,
                child: DropdownSearchFieldWidget<String>(
                  hintText: 'Select',
                  selectedValue: controller.selectedType.value,
                  asyncItems: (filter) async => ['UAS', 'UTS', 'TRY_OUT', 'REMEDIAL', 'QUIZ'],
                  onChanged: (val) => controller.selectedType.value = val,
                  itemAsString: (item) => item,
                  compareFn: (item, selectedItem) => item == selectedItem,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // 2. SCHEDULE & STATUS SECTION
        _buildSectionHeader('Schedule & Status', 'Set event timeline and visibility', Remix.calendar_event_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),

        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDatePicker(
                name: 'startDate',
                label: 'Start Date',
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDatePicker(
                name: 'endDate',
                label: AppHelper.translate("end_date"),
                textSub: textSub,
                inputBg: inputBg,
                borderColor: borderColor,
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDropdownWrapper(
                label: 'Status',
                textSub: textSub,
                child: DropdownSearchFieldWidget<String>(
                  hintText: 'Set Status',
                  selectedValue: controller.selectedStatus.value,
                  asyncItems: (filter) async => const ['DRAFT', 'PUBLISHED', 'ARCHIVED'],
                  onChanged: (val) => controller.selectedStatus.value = val,
                  itemAsString: (item) => item,
                  compareFn: (item, selectedItem) => item == selectedItem,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // 3. PARTICIPANTS SECTION
        _buildSectionHeader('Participants', 'Select targeted classes', Remix.group_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),
        _buildClassSelector(textSub),

        const SizedBox(height: 40),

        // --- TOMBOL AKSI BAWAH ---
        Row(
          children: [
            Expanded(
              flex: 1,
              child: SizedBox(
                height: 45,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Text(
                    AppHelper.translate("cancel"),
                    style: TextStyle(color: textSub, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 45,
                child: Obx(
                  () => DynamicButton(
                    onTap: controller.isSaving.value ? null : () => controller.saveData(),
                    backgroundColor: primaryColor,
                    hoverColor: primaryColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(8),
                    isLoading: controller.isSaving.value,
                    builder: (isHovered) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            (widget.eventId == null ? 'Save Event' : 'Update Event').toUpperCase(),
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
            ),
          ],
        ),
      ],
    );
  }

  // --- WIDGET HELPER: SECTION HEADER ---
  Widget _buildSectionHeader(String title, String subtitle, IconData icon, Color primaryColor, Color textMain, Color textSub) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: primaryColor, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: textMain),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
            ],
          ),
        ),
      ],
    );
  }

  // --- WIDGET HELPER: Responsive Row ---
  Widget _buildResponsiveRow({required bool isMobile, required List<Widget> children}) {
    if (isMobile) {
      // Unwrap Expanded/Flexible untuk mencegah crash unbounded height pada Column di Mobile[cite: 5]
      final mobileChildren = children.map((child) {
        if (child is Expanded) return child.child;
        if (child is Flexible) return child.child;
        return child;
      }).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: mobileChildren);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  // --- REUSABLE WIDGETS ---
  Widget _labelWidget(String label, Color textSub) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
    );
  }

  Widget _buildTextField({
    required String name,
    required String label,
    String? hint,
    int maxLines = 1,
    List<String? Function(String?)>? validators,
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: FormBuilderTextField(
            name: name,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            decoration: _cleanInputDecoration(hint: hint, inputBg: inputBg, borderColor: borderColor),
            validator: FormBuilderValidators.compose(validators ?? []),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({required String label, required Widget child, required Color textSub}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(height: 45, child: child),
      ],
    );
  }

  Widget _buildDatePicker({
    required String name,
    required String label,
    required Color textSub,
    required Color inputBg,
    required Color borderColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label, textSub),
        const SizedBox(height: 6),
        SizedBox(
          height: 45,
          child: FormBuilderDateTimePicker(
            name: name,
            inputType: InputType.both,
            format: DateFormat("dd MMM yyyy HH:mm"),
            style: AppDecoration.inputTextStyle(context),
            decoration: _cleanInputDecoration(
              hint: 'Pick Date',
              suffixIcon: Icon(Remix.calendar_event_line, size: 16, color: textSub),
              inputBg: inputBg,
              borderColor: borderColor,
            ),
            validator: FormBuilderValidators.required(),
          ),
        ),
      ],
    );
  }

  Widget _buildClassSelector(Color textSub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget('Select Assigned Classes', textSub),
        const SizedBox(height: 12),
        controller.availableClasses.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  "No classes available.",
                  style: TextStyle(color: textSub.withOpacity(0.5), fontSize: 13),
                ),
              )
            : FormBuilderCheckboxGroup<String>(
                name: 'targetClassIds',
                options: controller.availableClasses
                    .map(
                      (cls) => FormBuilderFieldOption(
                        value: cls['id'] as String,
                        child: Text(
                          cls['name'] as String,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                decoration: const mui.InputDecoration(border: mui.InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
                validator: FormBuilderValidators.required(errorText: "Select at least one class"),
                wrapDirection: Axis.horizontal,
                wrapRunSpacing: 12,
                wrapSpacing: 24,
                checkColor: Colors.white,
                activeColor: Theme.of(context).colorScheme.primary,
                itemDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
      ],
    );
  }

  // --- Styling Helpers ---
  mui.InputDecoration _cleanInputDecoration({String? hint, Widget? suffixIcon, required Color inputBg, required Color borderColor}) {
    return mui.InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: inputBg,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withOpacity(0.5)),
      ),
      errorBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.error.withOpacity(0.5)),
      ),
    );
  }
}
