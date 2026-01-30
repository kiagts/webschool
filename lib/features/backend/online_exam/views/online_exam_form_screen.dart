import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_form_controller.dart';

class OnlineExamFormScreen extends StatefulWidget {
  final String eventId;
  final String? examId;

  const OnlineExamFormScreen({super.key, required this.eventId, this.examId});

  @override
  State<OnlineExamFormScreen> createState() => _OnlineExamFormScreenState();
}

class _OnlineExamFormScreenState extends State<OnlineExamFormScreen> {
  late OnlineExamFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamFormController(context: context, eventId: widget.eventId, examId: widget.examId),
      tag: 'exam_form_${widget.examId ?? 'new'}',
    );
  }

  @override
  void dispose() {
    Get.delete<OnlineExamFormController>(tag: 'exam_form_${widget.examId ?? 'new'}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          widget.examId == null ? 'Create Online Exam' : 'Edit Online Exam',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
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
      padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: isMobile ? kSpacing : desktopContentPadding),
      child: Column(
        children: [
          _buildSectionHeader('Basic Information', EvaIcons.fileTextOutline),
          const SizedBox(height: 16),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 12,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              // Title
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 8,
                child: _buildTextField(
                  name: 'title',
                  label: 'Exam Title',
                  validators: [FormBuilderValidators.required()],
                ),
              ),
              // Code
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 4,
                child: _buildTextField(name: 'code', label: 'Exam Code'),
              ),
              // Subject
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildDropdownWrapper(
                  label: 'Subject',
                  child: Obx(
                    () => DropdownSearchFieldWidget<String>(
                      hintText: 'Select Subject',
                      selectedValue: controller.selectedSubject.value,
                      asyncItems: (filter) async => controller.subjects.map((e) => e['name'].toString()).where((name) => name.toLowerCase().contains(filter.toLowerCase())).toList(),
                      itemAsString: (item) => item,
                      compareFn: (i, s) => i == s,
                      onChanged: (val) {
                        final subj = controller.subjects.firstWhere((e) => e['name'] == val, orElse: () => {});
                        if (subj.isNotEmpty) controller.selectedSubject.value = subj['name'];
                      },
                    ),
                  ),
                ),
              ),
              // Category
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildDropdownWrapper(
                  label: 'Category',
                  child: DropdownSearchFieldWidget<String>(
                    hintText: 'Select Category',
                    selectedValue: controller.selectedCategory.value,
                    asyncItems: (filter) async => ['UAS', 'UTS', 'QUIZ', 'TRY_OUT'].where((e) => e.toLowerCase().contains(filter.toLowerCase())).toList(),
                    itemAsString: (item) => item,
                    compareFn: (i, s) => i == s,
                    onChanged: (val) => controller.selectedCategory.value = val,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),
          _buildSectionHeader('Security & Tokens', EvaIcons.shieldOutline),
          const SizedBox(height: 16),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 12,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              // Tokens
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildTokenField('startToken', 'Start Token'),
              ),
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildTokenField('endToken', 'End Token (Submission)'),
              ),

              // Submission Rule
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildTextField(
                  name: 'submissionAllowedInLastMinutes',
                  label: 'Allowed Submit Time (Minutes Remaining)',
                  hint: '0 for anytime, e.g. 15 for last 15 mins',
                  isNumeric: true,
                ),
              ),
              // Security Switches
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: Column(
                  children: [
                    FormBuilderSwitch(
                      name: 'enableSuspiciousProtection',
                      title: const Text('Cheating Protection', style: TextStyle(fontWeight: FontWeight.bold)),
                      decoration: const InputDecoration(border: InputBorder.none),
                      onChanged: (val) => controller.isSuspicionProtectionEnabled.value = val ?? false,
                    ),
                    Obx(
                      () => Visibility(
                        visible: controller.isSuspicionProtectionEnabled.value,
                        child: FormBuilderTextField(
                          name: 'suspiciousTolerance',
                          decoration: _cleanInputDecoration(hint: 'Tolerance count (e.g. 3)'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),
          _buildSectionHeader('Scheduling & Assignments', EvaIcons.calendarOutline),
          const SizedBox(height: 16),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 12,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              // Global Dates
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildDatePicker(name: 'startDate', label: 'Default Start Date'),
              ),
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: _buildDatePicker(name: 'endDate', label: 'Default End Date'),
              ),

              // Class Selector & Specific Configs
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _labelWidget('Select Assigned Classes'),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: FormBuilderCheckboxGroup<String>(
                        name: 'assignedClassIds',
                        options: controller.availableClasses.map((c) => FormBuilderFieldOption(value: c['id'] as String, child: Text(c['name']))).toList(),
                        decoration: const InputDecoration(border: InputBorder.none),
                        onChanged: (val) {
                          controller.selectedClassIds.assignAll(val ?? []);
                        },
                      ),
                    ),

                    const SizedBox(height: 16),
                    _labelWidget('Class Configurations (Schedule & Proctors)'),
                    const SizedBox(height: 8),
                    Obx(() {
                      if (controller.selectedClassIds.isEmpty) {
                        return const Text("Select classes above to configure.", style: TextStyle(color: Colors.grey));
                      }
                      return Column(
                        children: controller.selectedClassIds.map((classId) {
                          final className = controller.availableClasses.firstWhereOrNull((c) => c['id'] == classId)?['name'] ?? 'Class';

                          final customSchedule = controller.customClassSchedules[classId];
                          final customProctors = controller.customClassProctors[classId];

                          final isCustom = customSchedule != null || (customProctors != null && customProctors.isNotEmpty);

                          String subtitleText = "Default Schedule";
                          if (customSchedule != null) {
                            // FIXED: Corrected usage to AppHelper.formatDate
                            subtitleText = "${AppHelper.formatDate(customSchedule.start, format: 'dd MMM yyyy HH:mm')} - ${AppHelper.formatDate(customSchedule.end, format: 'dd MMM yyyy HH:mm')}";
                          }
                          if (customProctors != null && customProctors.isNotEmpty) {
                            subtitleText += "\n${customProctors.length} Proctor(s) Assigned";
                          }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              side: BorderSide(color: isCustom ? Theme.of(context).primaryColor : Colors.transparent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ListTile(
                              isThreeLine: true,
                              leading: Icon(Icons.class_, color: isCustom ? Theme.of(context).primaryColor : Colors.grey),
                              title: Text(className, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(subtitleText),
                              trailing: TextButton.icon(
                                icon: const Icon(Icons.settings, size: 16),
                                label: const Text("Config"),
                                onPressed: () => controller.editClassConfiguration(classId, className),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  // --- UI Components ---

  Widget _buildTokenField(String name, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FormBuilderTextField(
                name: name,
                decoration: _cleanInputDecoration(hint: 'Enter or Generate'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: "Generate Token",
              onPressed: () => controller.generateToken(name),
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).primaryColor, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
        ),
        const SizedBox(width: 12),
        Expanded(child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.5))),
      ],
    );
  }

  Widget _buildTextField({required String name, required String label, String? hint, bool isNumeric = false, List<String? Function(String?)>? validators}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        FormBuilderTextField(
          name: name,
          keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
          style: AppDecoration.inputTextStyle(context),
          decoration: _cleanInputDecoration(hint: hint),
          validator: FormBuilderValidators.compose(validators ?? []),
        ),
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
          decoration: _cleanInputDecoration(
            hint: 'Pick Date',
            suffixIcon: Icon(EvaIcons.calendarOutline, size: 20, color: Theme.of(context).disabledColor),
          ),
          validator: FormBuilderValidators.required(),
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

  Widget _labelWidget(String label) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
      ),
    );
  }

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
        borderSide: BorderSide(color: Theme.of(context).primaryColor),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          DynamicButton(
            onTap: () => Navigator.pop(context),
            builder: (_) => Text(
              "Cancel",
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontWeight: FontWeight.w600),
            ),
            backgroundColor: Colors.transparent,
          ),
          const SizedBox(width: 16),
          Obx(
            () => DynamicButton(
              onTap: controller.isSaving.value ? null : () => controller.saveData(),
              builder: (_) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: controller.isSaving.value
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text(
                        "Save Exam",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
