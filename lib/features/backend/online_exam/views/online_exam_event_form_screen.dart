import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.eventId == null ? 'Create Event' : 'Edit Event',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(EvaIcons.arrowBackOutline),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        return FormBuilder(
          key: controller.formKey,
          // !!! ADDED THIS LINE !!!
          initialValue: controller.initialValues,
          child: ResponsiveBuilder(
            mobileBuilder: (context, constraints) => _buildContent(isMobile: true),
            desktopBuilder: (context, constraints) => _buildContent(isMobile: false),
          ),
        );
      }),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildContent({required bool isMobile}) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: 20, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 20),
      child: Column(
        children: [
          // Section 1: General Information
          _buildSectionCard(
            title: 'General Info',
            icon: EvaIcons.infoOutline,
            color: Colors.blue,
            child: StaggeredGrid.count(
              crossAxisCount: isMobile ? 1 : 12,
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              children: [
                // Title
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 12,
                  child: _buildTextField(
                    name: 'title',
                    label: 'Event Title',
                    hint: 'e.g. Final Exam Semester 1 2024',
                    validators: [FormBuilderValidators.required()],
                  ),
                ),
                // Description
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 12,
                  child: _buildTextField(
                    name: 'description',
                    label: 'Description',
                    hint: 'Instructions or details...',
                    maxLines: 3,
                  ),
                ),
                // Academic Year
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 4,
                  child: Obx(
                    () => _buildDropdownWrapper(
                      label: 'Academic Year',
                      child: FormBuilderDropdown<String>(
                        name: 'running_year',
                        decoration: _cleanInputDecoration(hint: 'Select Year'),
                        items: controller.runningYears.map((year) {
                          return DropdownMenuItem<String>(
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
                // Semester (Updated with Custom Label)
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 4,
                  child: _buildDropdownWrapper(
                    label: 'Semester',
                    child: DropdownSearchFieldWidget<String>(
                      // labelText removed to avoid double labeling
                      hintText: 'Select',
                      selectedValue: controller.selectedSemester.value,
                      asyncItems: (filter) async => ['Ganjil', 'Genap', '1', '2'],
                      onChanged: (val) => controller.selectedSemester.value = val,
                      itemAsString: (item) => item,
                      compareFn: (item, selectedItem) => item == selectedItem,
                    ),
                  ),
                ),
                // Type (Updated with Custom Label)
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 4,
                  child: _buildDropdownWrapper(
                    label: 'Event Type',
                    child: DropdownSearchFieldWidget<String>(
                      // labelText removed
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
          ),
          const SizedBox(height: 20),

          // Section 2: Schedule & Status
          _buildSectionCard(
            title: 'Schedule & Status',
            icon: EvaIcons.calendarOutline,
            color: Colors.orange,
            child: StaggeredGrid.count(
              crossAxisCount: isMobile ? 1 : 12,
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              children: [
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 5,
                  child: _buildDatePicker(name: 'startDate', label: 'Start Date'),
                ),
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 5,
                  child: _buildDatePicker(name: 'endDate', label: 'End Date'),
                ),
                // Status (Updated with Custom Label)
                StaggeredGridTile.fit(
                  crossAxisCellCount: isMobile ? 1 : 2,
                  child: _buildDropdownWrapper(
                    label: 'Status',
                    child: DropdownSearchFieldWidget<String>(
                      // labelText removed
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
          ),
          const SizedBox(height: 20),

          // Section 3: Participants
          _buildSectionCard(
            title: 'Participants',
            icon: EvaIcons.peopleOutline,
            color: Colors.purple,
            child: _buildClassSelector(),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  // --- UI Components ---

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.5), height: 1),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String name,
    required String label,
    String? hint,
    int maxLines = 1,
    List<String? Function(String?)>? validators,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        FormBuilderTextField(
          name: name,
          maxLines: maxLines,
          style: AppDecoration.inputTextStyle(context),
          decoration: _cleanInputDecoration(hint: hint),
          validator: FormBuilderValidators.compose(validators ?? []),
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  Widget _buildDatePicker({required String name, required String label}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        FormBuilderDateTimePicker(
          name: name,
          inputType: InputType.both,
          format: DateFormat("dd MMM yyyy HH:mm"),
          style: AppDecoration.inputTextStyle(context),
          decoration: _cleanInputDecoration(
            hint: 'Pick Date',
            suffixIcon: Icon(EvaIcons.calendarOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          ),
          validator: FormBuilderValidators.required(),
        ),
      ],
    );
  }

  Widget _buildClassSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget('Select Assigned Classes'),
        const SizedBox(height: 12),
        controller.availableClasses.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  "No classes available.",
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
                decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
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

  InputDecoration _cleanInputDecoration({String? hint, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: Theme.of(context).canvasColor,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withOpacity(0.5)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.error.withOpacity(0.5)),
      ),
    );
  }

  Widget _labelWidget(String label) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          DynamicButton(
            onTap: () => Navigator.pop(context),
            builder: (_) => Text(
              AppHelper.translate('cancel').toTitleCase(),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: Colors.transparent,
          ),
          const SizedBox(width: 16),
          Obx(
            () => DynamicButton(
              onTap: controller.isSaving.value ? null : () => controller.saveData(),
              builder: (_) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (controller.isSaving.value) ...[
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      AppHelper.translate('save_changes').toTitleCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
              backgroundColor: Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}
