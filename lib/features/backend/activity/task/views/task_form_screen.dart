import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../controllers/task_form_controller.dart';
import 'class_task_config_screen.dart';

class TaskFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const TaskFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  late TaskFormController controller;
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // --- Tambahan: Worker untuk memantau status AI dan menampilkan Dialog ---
  late Worker _aiWorker;
  bool _isDialogShowing = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );

    // Memantau perubahan isGeneratingAi dan menampilkan Full Screen Dialog
    _aiWorker = ever(controller.isGeneratingAi, (bool isGenerating) {
      if (isGenerating) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          useSafeArea: false,
          barrierDismissible: false, // Mencegah dialog ditutup saat klik di luar
          useRootNavigator: true, // Membuatnya Full Screen menutupi App Bar
          barrierColor: Colors.transparent, // Warna bg sudah di-_AiThinkingOverlay
          builder: (context) => WillPopScope(
            onWillPop: () async => false, // Mencegah tombol back menutup dialog
            child: Material(
              type: MaterialType.transparency, // Mencegah teks tergaris bawah kuning
              child: _AiThinkingOverlay(language: controller.selectedAiLanguage.value),
            ),
          ),
        ).then((_) {
          _isDialogShowing = false;
        });
      } else {
        if (_isDialogShowing && mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          _isDialogShowing = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _aiWorker.dispose(); // Pastikan worker dihapus agar tidak bocor memori
    Get.delete<TaskFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Future<void> showClassSelectionDialog(BuildContext context) async {
    final selectedClass = Rxn<ClassroomModel>();

    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          AppHelper.translate('task_assignment').toTitleCase(),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownSearchFieldWidget<ClassroomModel>(
                  labelText: AppHelper.translate('select_class').toTitleCase(),
                  hintText: AppHelper.translate('select_class').toSentenceCase(),
                  selectedValue: selectedClass.value,
                  asyncItems: (filter) async => controller.classes.where((c) => !controller.classSchedules.containsKey(c.id)).toList(),
                  itemAsString: (item) => item.name ?? 'Unknown Class',
                  dropdownBuilder: (context, selectedItem) => Text(
                    selectedItem?.name ?? AppHelper.translate('select_class').toSentenceCase(),
                    style: AppDecoration.inputTextStyle(context),
                  ),
                  onChanged: (item) {
                    selectedClass.value = item;
                  },
                  compareFn: (i, s) => i.id == s.id,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel').toTitleCase(), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
          ),
          DynamicButton(
            onTap: () async {
              if (selectedClass.value != null) {
                Navigator.pop(ctx);
                AppRoutes.pushScreen(
                  context: context,
                  child: ClassTaskConfigScreen(
                    onSave: (classId, {startTime, endTime, isGroupTask, groupCount, groups}) {
                      controller.setClassSchedule(
                        classId,
                        startTime: startTime,
                        endTime: endTime,
                        isGroupTask: isGroupTask,
                        groupCount: groupCount,
                        groups: groups,
                      );
                    },
                    classroom: selectedClass.value!,
                    initialStartTime: controller.classSchedules[selectedClass.value!.id!]?['startTime']?.toDate(),
                    initialEndTime: controller.classSchedules[selectedClass.value!.id!]?['endTime']?.toDate(),
                    initialIsGroupTask: controller.classSchedules[selectedClass.value!.id!]?['isGroupTask'] ?? false,
                    initialGroupCount: controller.classSchedules[selectedClass.value!.id!]?['groupCount'] ?? 0,
                    initialGroups: List<Map<String, dynamic>>.from(controller.classSchedules[selectedClass.value!.id!]?['groups'] ?? []),
                  ),
                );
              } else {
                AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
              }
            },
            backgroundColor: Theme.of(context).primaryColor,
            borderRadius: BorderRadius.circular(6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(AppHelper.translate('select').toTitleCase(), style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
      alignment: Alignment.center,
    );
  }

  Widget _futuristicFormBuilderField(
    String name,
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? hint,
    required Color textSub,
    required Color inputBg,
    Widget? prefixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub, letterSpacing: 0.2),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: maxLines == 1 ? 40 : null,
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} ${title.toLowerCase()}...',
              borderRadius: 6,
              bgColor: inputBg,
              prefixIcon: prefixIcon,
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
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Remix.task_line, color: Colors.purple, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('task_details').toTitleCase(),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: textMain),
                    ),
                    Text(AppHelper.translate('enter_task_information'), style: TextStyle(fontSize: 11, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildAiGenerationSection(isDark, primaryColor, cardBg, textMain, textSub, borderColor, inputBg),
          const SizedBox(height: 16),

          _futuristicFormBuilderField(
            'title',
            AppHelper.translate('title'),
            controller.titleController,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 12),

          isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('module')}*",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            child: Obx(
                              () => DropdownSearchFieldWidget<Module>(
                                labelText: '',
                                hintText: AppHelper.translate('select_module'),
                                selectedValue: controller.selectedModule.value,
                                asyncItems: (filter) async => controller.modules,
                                itemAsString: (item) => item.title ?? 'Unknown Module',
                                dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                                onChanged: (item) async {
                                  controller.selectedModule.value = item;
                                  await controller.loadLearningUnits();
                                  controller.selectedLearningUnit.value = null;
                                  controller.classes.clear();
                                  controller.classSchedules.clear();
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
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
                            "${AppHelper.translate('learning_unit')}*",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            child: Obx(
                              () => DropdownSearchFieldWidget<LearningUnit>(
                                labelText: '',
                                hintText: AppHelper.translate('select_learning_unit'),
                                selectedValue: controller.selectedLearningUnit.value,
                                asyncItems: (filter) async => controller.learningUnits,
                                itemAsString: (item) => item.title ?? 'Unknown Unit',
                                dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                                onChanged: (item) async {
                                  controller.selectedLearningUnit.value = item;
                                  await controller.loadClasses();
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('module')}*",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: inputBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Obx(
                            () => DropdownSearchFieldWidget<Module>(
                              labelText: '',
                              hintText: AppHelper.translate('select_module'),
                              selectedValue: controller.selectedModule.value,
                              asyncItems: (filter) async => controller.modules,
                              itemAsString: (item) => item.title ?? 'Unknown Module',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedModule.value = item;
                                await controller.loadLearningUnits();
                                controller.selectedLearningUnit.value = null;
                                controller.classes.clear();
                                controller.classSchedules.clear();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('learning_unit')}*",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: inputBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Obx(
                            () => DropdownSearchFieldWidget<LearningUnit>(
                              labelText: '',
                              hintText: AppHelper.translate('select_learning_unit'),
                              selectedValue: controller.selectedLearningUnit.value,
                              asyncItems: (filter) async => controller.learningUnits,
                              itemAsString: (item) => item.title ?? 'Unknown Unit',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedLearningUnit.value = item;
                                await controller.loadClasses();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 12),

          isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('priority')}*",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            child: DropdownSearchFieldWidget<String>(
                              labelText: '',
                              hintText: AppHelper.translate('select_priority'),
                              selectedValue: controller.priority.value,
                              asyncItems: (filter) async => ['Low', 'Medium', 'High'],
                              itemAsString: (item) => item,
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem ?? AppHelper.translate('select_priority'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) => controller.priority.value = item!,
                              compareFn: (i, s) => i == s,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _futuristicFormBuilderField(
                        'passing_grade',
                        AppHelper.translate('passing_grade'),
                        controller.passingGradeController,
                        type: TextInputType.number,
                        textSub: textSub,
                        inputBg: inputBg,
                        validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric()]),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('priority')}*",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: inputBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: DropdownSearchFieldWidget<String>(
                            labelText: '',
                            hintText: AppHelper.translate('select_priority'),
                            selectedValue: controller.priority.value,
                            asyncItems: (filter) async => ['Low', 'Medium', 'High'],
                            itemAsString: (item) => item,
                            dropdownBuilder: (context, selectedItem) => Text(selectedItem ?? AppHelper.translate('select_priority'), style: AppDecoration.inputTextStyle(context)),
                            onChanged: (item) => controller.priority.value = item!,
                            compareFn: (i, s) => i == s,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _futuristicFormBuilderField(
                      'passing_grade',
                      AppHelper.translate('passing_grade'),
                      controller.passingGradeController,
                      type: TextInputType.number,
                      textSub: textSub,
                      inputBg: inputBg,
                      validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric()]),
                    ),
                  ],
                ),
          const SizedBox(height: 12),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('attachment').toTitleCase(),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub, letterSpacing: 0.2),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: FormBuilderTextField(
                        name: 'attachment',
                        controller: controller.attachmentController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate('enter_attachment_url').toTitleCase(),
                          borderRadius: 6,
                          bgColor: inputBg,
                          prefixIcon: Icon(Remix.file_line, color: textSub, size: 16),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DynamicButton(
                    onTap: () async {
                      final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png']);
                      if (file != null) {
                        controller.attachmentFile.value = file;
                        controller.attachmentController.text = file.name;
                      }
                    },
                    backgroundColor: isDark ? inputBg : const Color(0xFFFAFAFA),
                    borderRadius: BorderRadius.circular(6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    builder: (_) => Icon(Remix.upload_cloud_2_line, color: textSub, size: 18),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),

          Text(
            AppHelper.translate('task_content').toTitleCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textSub),
          ),
          const SizedBox(height: 6),
          CustomTextArea(contents: controller.taskContent, isEditing: RxBool(false), onSaveContent: (content) async {}, hintText: AppHelper.translate('type_task_content_here')),
          const SizedBox(height: 24),

          Divider(color: borderColor, height: 1),
          const SizedBox(height: 16),
          _buildRubricField(primaryColor, textSub, inputBg, borderColor),
          const SizedBox(height: 24),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('class_assignment').toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 0.5),
              ),
              DynamicButton(
                onTap: () => showClassSelectionDialog(context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.add_line, color: Colors.white, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate('add_class').toTitleCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                backgroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Obx(
            () => Column(
              children: [
                for (var entry in controller.classSchedules.entries)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              controller.classes.firstWhereOrNull((c) => c.id == entry.key)?.name ?? '...',
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: textMain),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () async {
                                    final selectedClass = controller.classes.firstWhere(
                                      (c) => c.id == entry.key,
                                      orElse: () => ClassroomModel(id: entry.key, name: 'Unknown Class'),
                                    );

                                    AppRoutes.pushScreen(
                                      context: context,
                                      child: ClassTaskConfigScreen(
                                        onSave: (classId, {startTime, endTime, isGroupTask, groupCount, groups}) {
                                          controller.setClassSchedule(classId, startTime: startTime, endTime: endTime, isGroupTask: isGroupTask, groupCount: groupCount, groups: groups);
                                        },
                                        classroom: selectedClass,
                                        initialStartTime: (entry.value['startTime'] as Timestamp?)?.toDate(),
                                        initialEndTime: (entry.value['endTime'] as Timestamp?)?.toDate(),
                                        initialIsGroupTask: entry.value['isGroupTask'] ?? false,
                                        initialGroupCount: entry.value['groupCount'] ?? 0,
                                        initialGroups: List<Map<String, dynamic>>.from(entry.value['groups'] ?? []),
                                      ),
                                    );
                                  },
                                  child: Icon(Remix.edit_line, color: primaryColor, size: 16),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: () => controller.classSchedules.remove(entry.key),
                                  child: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 16),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${AppHelper.translate('schedule').toTitleCase()}: ${AppHelper.dateFormat(timestamp: entry.value['startTime'], format: 'dd MMM yyyy, hh:mm a')} - ${AppHelper.dateFormat(timestamp: entry.value['endTime'], format: 'dd MMM yyyy, hh:mm a')}',
                          style: TextStyle(fontSize: 10, color: textSub),
                        ),
                        if (entry.value['isGroupTask'] == true) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  AppHelper.translate('group_task').toUpperCase(),
                                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: primaryColor),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${entry.value['groupCount']} ${AppHelper.translate('groups')}',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: textSub),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 40,
            child: Obx(
              () => DynamicButton(
                onTap: () {
                  if (_formKey.currentState!.validate()) controller.saveData(context);
                },
                backgroundColor: primaryColor,
                borderRadius: BorderRadius.circular(6),
                isLoading: controller.isLoading.value,
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate(widget.activity == null ? 'add_task' : 'update_task').toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1.0),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 14),
                  ],
                ),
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
        iconTheme: IconThemeData(color: textMain, size: 20),
        centerTitle: true,
        title: Text(
          AppHelper.translate(widget.activity == null ? 'add_task' : 'edit_task').toUpperCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 1.0),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 16 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              // --- Hapus Stack dan Obx dari sini, cukup scrollview saja ---
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 24 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 40),
                child: FormBuilder(key: _formKey, child: bodyContent()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- UI Upload PDF & Text Input ---
  Widget _buildAiGenerationSection(bool isDark, Color primaryColor, Color cardBg, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? inputBg : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.magic_line, color: primaryColor, size: 16),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate('generate_with_ai').toTitleCase(),
                style: TextStyle(color: primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(context, hintText: 'e.g., Physics Lab Report or leave empty if using PDF', bgColor: isDark ? cardBg : Colors.white),
            style: AppDecoration.inputTextStyle(context),
            maxLines: 2,
          ),
          const SizedBox(height: 10),

          // UI Upload PDF
          Obx(
            () => Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: controller.aiPdfFileName.value != null ? primaryColor.withOpacity(0.1) : (isDark ? cardBg : Colors.white),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: controller.aiPdfFileName.value != null ? primaryColor : borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.file_pdf_line, size: 14, color: controller.aiPdfFileName.value != null ? primaryColor : textSub),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            controller.aiPdfFileName.value ?? 'Attach PDF as reference (Optional)',
                            style: TextStyle(fontSize: 11, color: controller.aiPdfFileName.value != null ? primaryColor : textSub),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (controller.aiPdfFileName.value != null)
                          InkWell(
                            onTap: () {
                              controller.aiPdfFileName.value = null;
                              controller.aiPdfContextText.value = '';
                            },
                            child: const Icon(Remix.close_circle_line, size: 14, color: Colors.redAccent),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DynamicButton(
                  onTap: () => controller.pickAndExtractPdfForAi(),
                  isLoading: controller.isExtractingPdf.value,
                  backgroundColor: isDark ? cardBg : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  builder: (_) => Icon(Remix.upload_cloud_line, color: textMain, size: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 34,
                decoration: BoxDecoration(
                  color: isDark ? cardBg : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Obx(
                  () => DropdownButton<String>(
                    value: controller.selectedAiLanguage.value,
                    underline: const SizedBox(),
                    icon: Icon(Remix.arrow_down_s_line, size: 14, color: textSub),
                    dropdownColor: cardBg,
                    items: ['English', 'Indonesian']
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(lang, style: TextStyle(fontSize: 11, color: textMain)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) controller.setAiLanguage(val);
                    },
                  ),
                ),
              ),
              SizedBox(
                height: 34,
                child: DynamicButton(
                  onTap: () => controller.generateAiContent(),
                  backgroundColor: primaryColor,
                  borderRadius: BorderRadius.circular(6),
                  builder: (isHovered) => Row(
                    children: [
                      const Icon(Remix.sparkling_line, color: Colors.white, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('generate'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 11),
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

  Widget _buildRubricField(Color primaryColor, Color textSub, Color inputBg, Color borderColor) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${AppHelper.translate('rubric').toTitleCase()}*',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
            ),
            DynamicButton(
              onTap: controller.addRubricItem,
              backgroundColor: isDark ? inputBg : Colors.white,
              borderRadius: BorderRadius.circular(30),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.add_line, color: textSub, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate('add_criterion').toTitleCase(),
                    style: TextStyle(color: textSub, fontSize: 10, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Obx(
          () => ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.rubricItems.length,
            itemBuilder: (context, index) {
              final item = controller.rubricItems[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${AppHelper.translate('criterion').toUpperCase()} ${index + 1}',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: primaryColor, letterSpacing: 0.5),
                        ),
                        InkWell(
                          onTap: () => controller.removeRubricItem(item),
                          child: const Icon(Remix.delete_bin_6_line, color: Colors.redAccent, size: 14),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _futuristicFormBuilderField(
                            'criterion_$index',
                            AppHelper.translate('criterion'),
                            item['criterion']!,
                            hint: AppHelper.translate('enter_criterion').toSentenceCase(),
                            textSub: textSub,
                            inputBg: Theme.of(context).cardColor,
                            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 80,
                          child: _futuristicFormBuilderField(
                            'points_$index',
                            AppHelper.translate('points'),
                            item['points']!,
                            hint: 'e.g. 10',
                            textSub: textSub,
                            inputBg: Theme.of(context).cardColor,
                            type: TextInputType.number,
                            validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric()]),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AiThinkingOverlay extends StatefulWidget {
  final String language;

  const _AiThinkingOverlay({super.key, required this.language});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;
  final List<String> _thinkingMessages = ["Analyzing task requirements...", "Generating instructions...", "Drafting assessment criteria...", "Designing rubrics...", "Finalizing task details..."];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(CurvedAnimation(parent: _animController, curve: Curves.easeInOut));
    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _textIndex = (_textIndex + 1) % _thinkingMessages.length);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String currentMsg = _thinkingMessages[_textIndex];
    if (widget.language == 'Indonesian') {
      currentMsg = ["Menganalisis kebutuhan tugas...", "Membuat instruksi...", "Menyusun kriteria penilaian...", "Merancang rubrik...", "Menyelesaikan detail tugas..."][_textIndex];
    }
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.3),
      child: Center(
        child: Container(
          height: 180,
          width: 220,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 15, spreadRadius: 2)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.openai_fill, size: 36, color: Theme.of(context).primaryColor),
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
