import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_form_controller.dart';
import 'online_exam_question_management_screen.dart';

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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.examId == null ? 'Create Online Exam' : 'Edit Online Exam',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        centerTitle: true,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(EvaIcons.arrowBackOutline),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: Theme.of(context).dividerColor.withOpacity(0.08), height: 1),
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
      padding: EdgeInsets.symmetric(vertical: 20, horizontal: isMobile ? 16 : desktopContentPadding),
      child: Column(
        children: [
          // 1. Basic Info
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Basic Information', EvaIcons.fileTextOutline),
                const SizedBox(height: 20),
                StaggeredGrid.count(
                  crossAxisCount: isMobile ? 1 : 12,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  children: [
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 8,
                      child: _buildTextField(name: 'title', label: 'Exam Title', validators: [FormBuilderValidators.required()]),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 4,
                      child: _buildTextField(name: 'code', label: 'Exam Code'),
                    ),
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
                    // Supported Platforms
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _labelWidget('Supported Platforms'),
                          const SizedBox(height: 8),
                          FormBuilderCheckboxGroup<String>(
                            name: 'supportedPlatforms',
                            options: const [
                              FormBuilderFieldOption(value: 'Web', child: Text('Web Browser')),
                              FormBuilderFieldOption(value: 'Android', child: Text('Android App')),
                              FormBuilderFieldOption(value: 'iOS', child: Text('iOS App')),
                              FormBuilderFieldOption(value: 'Windows', child: Text('Windows App')),
                            ],
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                            ),
                            activeColor: Theme.of(context).primaryColor,
                            checkColor: Colors.white,
                            wrapDirection: Axis.horizontal,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. Questions Configuration
          _buildQuestionsSection(isMobile),

          const SizedBox(height: 16),

          // 3. Security
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Security & Tokens', EvaIcons.shieldOutline),
                const SizedBox(height: 20),
                StaggeredGrid.count(
                  crossAxisCount: isMobile ? 1 : 12,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  children: [
                    StaggeredGridTile.fit(crossAxisCellCount: isMobile ? 1 : 6, child: _buildTokenField('startToken', 'Start Token')),
                    StaggeredGridTile.fit(crossAxisCellCount: isMobile ? 1 : 6, child: _buildTokenField('endToken', 'End Token')),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 12,
                      child: _buildTextField(
                        name: 'submissionAllowedInLastMinutes',
                        label: 'Allowed Submit Time',
                        hint: '0 for anytime',
                        isNumeric: true,
                        suffixText: "Mins",
                      ),
                    ),

                    // --- KIOSK MODE SWITCH ---
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        ),
                        child: FormBuilderSwitch(
                          name: 'kioskMode',
                          title: Text(
                            'Kiosk Mode',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                          ),
                          subtitle: Text(
                            'Lock device to prevent switching apps',
                            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          activeColor: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),

                    // --- ANTI-CHEATING SWITCH ---
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        ),
                        child: Column(
                          children: [
                            FormBuilderSwitch(
                              name: 'enableSuspiciousProtection',
                              title: Text(
                                'Anti-Cheating',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                              ),
                              subtitle: Text(
                                'Detect suspicious activities',
                                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              activeColor: Theme.of(context).primaryColor,
                              onChanged: (val) => controller.isSuspicionProtectionEnabled.value = val ?? false,
                            ),
                            Obx(
                              () => AnimatedSwitcher(
                                duration: const Duration(milliseconds: 300),
                                child: controller.isSuspicionProtectionEnabled.value
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: FormBuilderTextField(
                                          name: 'suspiciousTolerance',
                                          decoration: _cleanInputDecoration(hint: 'Tolerance limit (e.g. 3)', isCompact: true),
                                          keyboardType: TextInputType.number,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // --- AI PROCTORING SWITCH ---
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        ),
                        child: Column(
                          children: [
                            FormBuilderSwitch(
                              name: 'enableAiProctoring',
                              title: Text(
                                'AI Proctoring',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                              ),
                              subtitle: Text(
                                'Face & activity tracking',
                                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              activeColor: Theme.of(context).primaryColor,
                              onChanged: (val) => controller.isAiProctoringEnabled.value = val ?? false,
                            ),
                            Obx(
                              () => AnimatedSwitcher(
                                duration: const Duration(milliseconds: 300),
                                child: controller.isAiProctoringEnabled.value
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: FormBuilderTextField(
                                          name: 'aiProctoringTolerance',
                                          decoration: _cleanInputDecoration(hint: 'Tolerance limit (e.g. 2)', isCompact: true),
                                          keyboardType: TextInputType.number,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Scheduling
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Scheduling & Assignments', EvaIcons.calendarOutline),
                const SizedBox(height: 20),
                StaggeredGrid.count(
                  crossAxisCount: isMobile ? 1 : 12,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  children: [
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: _buildDatePicker(
                        name: 'startDate',
                        label: 'Default Start Date',
                        onChanged: (val) => controller.onGlobalScheduleChanged(),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: _buildDatePicker(
                        name: 'endDate',
                        label: 'Default End Date',
                        onChanged: (val) => controller.onGlobalScheduleChanged(),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: isMobile ? 1 : 6,
                      child: _buildTextField(
                        name: 'durationMinutes',
                        label: 'Duration (Minutes)',
                        isNumeric: true,
                        validators: [FormBuilderValidators.required(), FormBuilderValidators.numeric()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _labelWidget('Select Assigned Classes'),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 180),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  child: Scrollbar(
                    child: SingleChildScrollView(
                      child: FormBuilderCheckboxGroup<String>(
                        name: 'assignedClassIds',
                        options: controller.availableClasses
                            .map(
                              (c) => FormBuilderFieldOption(
                                value: c['id'] as String,
                                child: Text(c['name'], style: const TextStyle(fontSize: 13)),
                              ),
                            )
                            .toList(),
                        decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                        onChanged: (val) => controller.selectedClassIds.assignAll(val ?? []),
                        activeColor: Theme.of(context).primaryColor,
                        checkColor: Colors.white,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                _labelWidget('Class Configuration'),
                const SizedBox(height: 12),

                // Class List
                Obx(() {
                  if (controller.selectedClassIds.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1), style: BorderStyle.solid),
                      ),
                      child: Center(
                        child: Text("Select classes to configure.", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                      ),
                    );
                  }

                  return Column(
                    children: controller.sortedSelectedClassIds.map((classId) {
                      final className = controller.availableClasses.firstWhereOrNull((c) => c['id'] == classId)?['name'] ?? 'Class';
                      final customSchedule = controller.customClassSchedules[classId];
                      final customProctors = controller.customClassProctors[classId];
                      final isCustom = customSchedule != null || (customProctors != null && customProctors.isNotEmpty);

                      String subtitleText = customSchedule != null ? "${AppHelper.formatDate(customSchedule.start, format: 'dd MMM HH:mm')} - ${AppHelper.formatDate(customSchedule.end, format: 'dd MMM HH:mm')}" : "Using default schedule";

                      String proctorText = (customProctors != null && customProctors.isNotEmpty) ? customProctors.map((id) => controller.getTeacherName(id)).join(", ") : "No proctors assigned";

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isCustom ? Theme.of(context).primaryColor.withOpacity(0.02) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isCustom ? Theme.of(context).primaryColor.withOpacity(0.15) : Theme.of(context).dividerColor.withOpacity(0.08)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: isCustom ? Theme.of(context).primaryColor.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1),
                            child: Icon(EvaIcons.browserOutline, size: 18, color: isCustom ? Theme.of(context).primaryColor : Theme.of(context).iconTheme.color?.withOpacity(0.7)),
                          ),
                          title: Text(
                            className,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(EvaIcons.clockOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(subtitleText, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7))),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(EvaIcons.personOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      proctorText,
                                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: InkWell(
                            onTap: () => _showConfigDialog(context, classId, className),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.transparent),
                              ),
                              child: Icon(EvaIcons.settings2Outline, size: 18, color: Theme.of(context).iconTheme.color?.withOpacity(0.5)),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }

  Widget _buildQuestionsSection(bool isMobile) {
    return _buildShadowContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Questions Configuration', EvaIcons.questionMarkCircleOutline),
          const SizedBox(height: 20),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 12,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _labelWidget('Questions to Show'),
                    const SizedBox(height: 8),
                    FormBuilderTextField(
                      name: 'numberOfQuestions',
                      controller: controller.numberOfQuestionsController,
                      keyboardType: TextInputType.number,
                      style: AppDecoration.inputTextStyle(context),
                      decoration: _cleanInputDecoration(hint: 'e.g. 10', isCompact: true),
                      validator: FormBuilderValidators.compose([
                        FormBuilderValidators.required(),
                        FormBuilderValidators.numeric(),
                      ]),
                    ),
                  ],
                ),
              ),
              StaggeredGridTile.fit(
                crossAxisCellCount: isMobile ? 1 : 6,
                child: Padding(
                  padding: EdgeInsets.only(top: isMobile ? 0 : 24.0),
                  child: FormBuilderSwitch(
                    name: 'isRandomQuestion',
                    title: Text(
                      'Randomize Questions',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    activeColor: Theme.of(context).primaryColor,
                    initialValue: controller.initialValues['isRandomQuestion'] ?? true,
                    decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.zero),
                  ),
                ),
              ),

              StaggeredGridTile.fit(
                crossAxisCellCount: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.transparent),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
                        ),
                        child: Icon(EvaIcons.layersOutline, color: Theme.of(context).primaryColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Obx(
                          () => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Question Pool",
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "${controller.examQuestions.length} Questions Added",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: controller.examQuestions.isEmpty ? Colors.red.shade400 : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => OnlineExamQuestionManagementScreen(
                                questions: controller.examQuestions,
                                onSave: (updated) {
                                  controller.examQuestions.assignAll(updated);
                                },
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.edit2Outline, color: Theme.of(context).primaryColor, size: 16),
                              if (!isMobile) ...[
                                const SizedBox(width: 6),
                                Text(
                                  "Manage",
                                  style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showConfigDialog(BuildContext context, String classId, String className) {
    ExamTimeWindow schedule = controller.getClassScheduleOrGlobal(classId);
    List<String> currentProctors = List.from(controller.getClassProctors(classId));
    DateTime tempStart = schedule.start;
    DateTime tempEnd = schedule.end;
    String searchQuery = '';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final filteredTeachers = controller.teachers.where((t) {
            final name = (t['name'] as String).toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();

          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.only(left: 24, top: 24, right: 24, bottom: 8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Configure Class", style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                const SizedBox(height: 4),
                Text(className, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    _labelWidget("Schedule Override"),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTimeTile("Start", tempStart, () async {
                            final picked = await _pickDateTime(context, tempStart);
                            if (picked != null) setState(() => tempStart = picked);
                          }),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTimeTile("End", tempEnd, () async {
                            final picked = await _pickDateTime(context, tempEnd);
                            if (picked != null) setState(() => tempEnd = picked);
                          }),
                        ),
                      ],
                    ),
                    Divider(height: 32, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    _labelWidget("Assigned Proctors"),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search teacher...',
                        hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        prefixIcon: const Icon(EvaIcons.searchOutline, size: 18),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                        filled: true,
                        fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                        ),
                      ),
                      style: const TextStyle(fontSize: 13),
                      onChanged: (val) {
                        setState(() {
                          searchQuery = val;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      decoration: BoxDecoration(
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: filteredTeachers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(controller.teachers.isEmpty ? "No teachers found." : "No teachers match your search.", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredTeachers.length,
                              separatorBuilder: (_, __) => Divider(height: 1, indent: 16, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                              itemBuilder: (ctx, index) {
                                final teacher = filteredTeachers[index];
                                final isSelected = currentProctors.contains(teacher['id']);
                                return CheckboxListTile(
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor,
                                  checkColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                  title: Text(teacher['name'], style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface)),
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        currentProctors.add(teacher['id']);
                                      } else {
                                        currentProctors.remove(teacher['id']);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.all(16),
            actions: [
              TextButton(
                onPressed: () {
                  controller.removeClassConfig(classId);
                  Navigator.pop(context);
                },
                child: Text(
                  "Reset",
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Theme.of(context).primaryColor,
                  elevation: 0,
                ),
                onPressed: () {
                  controller.updateClassConfig(classId, ExamTimeWindow(start: tempStart, end: tempEnd), currentProctors);
                  Navigator.pop(context);
                },
                child: const Text("Save"),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTimeTile(String label, DateTime time, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            const SizedBox(height: 4),
            Text(
              AppHelper.formatDate(time, format: 'dd MMM HH:mm'),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Theme.of(context).colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext context, DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (date == null) return null;
    if (!context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Widget _buildShadowContainer({required Widget child}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(isDark ? 0.2 : 0.08)),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Theme.of(context).primaryColor.withOpacity(0.015),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, color: Theme.of(context).primaryColor, size: 16),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
        ),
      ],
    );
  }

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
                decoration: _cleanInputDecoration(hint: 'Empty to auto-gen', isCompact: true),
                style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => controller.generateToken(name),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                child: Icon(EvaIcons.refreshOutline, size: 18, color: Theme.of(context).primaryColor),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTextField({required String name, required String label, String? hint, bool isNumeric = false, String? suffixText, List<String? Function(String?)>? validators}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        FormBuilderTextField(
          name: name,
          keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
          style: AppDecoration.inputTextStyle(context),
          decoration: _cleanInputDecoration(hint: hint, suffixText: suffixText, isCompact: true),
          validator: FormBuilderValidators.compose(validators ?? []),
        ),
      ],
    );
  }

  Widget _buildDatePicker({required String name, required String label, void Function(DateTime?)? onChanged}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        FormBuilderDateTimePicker(
          name: name,
          inputType: InputType.both,
          format: DateFormat("dd MMM yyyy HH:mm"),
          style: AppDecoration.inputTextStyle(context)!.copyWith(fontSize: 13),
          decoration: _cleanInputDecoration(
            hint: 'Pick Date',
            suffixIcon: Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            isCompact: true,
          ),
          validator: FormBuilderValidators.required(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({required String label, required Widget child}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_labelWidget(label), const SizedBox(height: 8), child]);
  }

  Widget _labelWidget(String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
      ),
    );
  }

  InputDecoration _cleanInputDecoration({String? hint, Widget? suffixIcon, String? suffixText, bool isCompact = false}) {
    return AppDecoration.customInputDecoration(
      context,
      hintText: hint,
      suffixIcon: suffixIcon,
    ).copyWith(
      isDense: true,
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isCompact ? 12 : 16),
      suffixText: suffixText,
      suffixStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08))),
        boxShadow: Theme.of(context).brightness == Brightness.light ? [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, -4))] : [],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              "Cancel",
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Obx(
            () => FilledButton(
              onPressed: controller.isSaving.value ? null : () => controller.saveData(),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: controller.isSaving.value
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text(
                      "Save Exam",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
