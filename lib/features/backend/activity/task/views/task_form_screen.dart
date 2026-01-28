import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../controllers/task_form_controller.dart';
import 'package:skulhub/constans/app_constants.dart';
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
  }

  @override
  void dispose() {
    Get.delete<TaskFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Future<void> showClassSelectionDialog(BuildContext context) async {
    final selectedClass = Rxn<ClassroomModel>();

    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AppHelper.translate('task_assignment').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(minWidth: 400),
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
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              if (selectedClass.value != null) {
                Navigator.pop(ctx);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ClassTaskConfigScreen(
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
                  ),
                );
              } else {
                AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
              }
            },
            child: Text(AppHelper.translate('select').toTitleCase()),
          ),
        ],
      ),
      alignment: Alignment.center,
    );
  }

  // ---------------------------------------------------------------------------
  // AI UI COMPONENT
  // ---------------------------------------------------------------------------
  Widget _buildAiGenerationSection() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      margin: const EdgeInsets.only(bottom: kSpacing * 2),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.05),
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
        borderRadius: BorderRadius.circular(kBorderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.magic_line, color: Theme.of(context).primaryColor),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('generate_with_ai').toTitleCase(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing),
          Text(
            AppHelper.translate('enter_topic_prompt').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: 'e.g., Physics Lab Report: Projectile Motion',
            ),
            style: AppDecoration.inputTextStyle(context),
            maxLines: 2,
          ),
          const SizedBox(height: kSpacing),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Obx(
                  () => DropdownButton<String>(
                    value: controller.selectedAiLanguage.value,
                    underline: const SizedBox(),
                    items: ['English', 'Indonesian'].map((lang) {
                      return DropdownMenuItem(
                        value: lang,
                        child: Text(
                          lang,
                          style: AppDecoration.inputTextStyle(context),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) controller.setAiLanguage(val);
                    },
                  ),
                ),
              ),
              const SizedBox(width: kSpacing),
              DynamicButton(
                onTap: () => controller.generateAiContent(),
                builder: (isHovered) => Row(
                  children: [
                    Icon(Remix.sparkling_line, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate('generate').toTitleCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentField() => Row(
    children: [
      Expanded(
        child: FormBuilderTextField(
          name: 'attachment',
          controller: controller.attachmentController,
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('attachment').toTitleCase(),
            hintText: AppHelper.translate('enter_attachment_url').toTitleCase(),
            prefixIcon: Icon(Remix.file_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          style: AppDecoration.inputTextStyle(context),
        ),
      ),
      SizedBox(width: 8),
      IconButton(
        icon: const Icon(Remix.upload_cloud_2_line),
        onPressed: () async {
          final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png']);
          if (file != null) {
            controller.attachmentFile.value = file;
            controller.attachmentController.text = file.name;
          }
        },
      ),
    ],
  );

  Widget _buildModuleField() => DropdownSearchFieldWidget<Module>(
    labelText: '${AppHelper.translate('module').toTitleCase()}*',
    hintText: AppHelper.translate('select_module').toSentenceCase(),
    selectedValue: controller.selectedModule.value,
    asyncItems: (filter) async => controller.modules,
    itemAsString: (item) => item.title ?? 'Unknown Module',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_module').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) async {
      controller.selectedModule.value = item;
      await controller.loadLearningUnits();
      controller.selectedLearningUnit.value = null;
      controller.classes.clear();
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildLearningUnitField() => DropdownSearchFieldWidget<LearningUnit>(
    labelText: '${AppHelper.translate('learning_unit').toTitleCase()}*',
    hintText: AppHelper.translate('select_learning_unit').toSentenceCase(),
    selectedValue: controller.selectedLearningUnit.value,
    asyncItems: (filter) async => controller.learningUnits,
    itemAsString: (item) => item.title ?? 'Unknown Unit',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_learning_unit').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) async {
      controller.selectedLearningUnit.value = item;
      await controller.loadClasses();
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildRubricField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('rubric').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      SizedBox(height: kSpacing),
      Obx(
        () => Column(
          children: [
            for (var item in controller.rubricItems)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: FormBuilderTextField(
                        name: 'criterion_${controller.rubricItems.indexOf(item)}',
                        controller: item['criterion'],
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: controller.rubricItems.indexOf(item) == 0 ? AppHelper.translate('criterion').toTitleCase() : '',
                          hintText: AppHelper.translate('criterion').toTitleCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                      ),
                    ),
                    SizedBox(width: kSpacing),
                    SizedBox(
                      width: 100,
                      child: FormBuilderTextField(
                        name: 'points_${controller.rubricItems.indexOf(item)}',
                        controller: item['points'],
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: controller.rubricItems.indexOf(item) == 0 ? AppHelper.translate('points').toTitleCase() : '',
                          hintText: AppHelper.translate('points').toTitleCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        keyboardType: TextInputType.number,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          FormBuilderValidators.numeric(),
                        ]),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        EvaIcons.trashOutline,
                        color: Theme.of(context).colorScheme.error,
                        size: 20,
                      ),
                      onPressed: () => controller.removeRubricItem(item),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      SizedBox(height: kSpacing),
      TextButton.icon(
        icon: Icon(Icons.add),
        label: Text(AppHelper.translate('add_criterion').toSentenceCase()),
        onPressed: controller.addRubricItem,
      ),
    ],
  );

  Widget _buildPriorityField() => DropdownSearchFieldWidget<String>(
    labelText: '${AppHelper.translate('priority').toTitleCase()}*',
    hintText: AppHelper.translate('select_priority').toSentenceCase(),
    selectedValue: controller.priority.value,
    asyncItems: (filter) async => ['Low', 'Medium', 'High'],
    itemAsString: (item) => item,
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem ?? AppHelper.translate('select_priority').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) => controller.priority.value = item!,
    compareFn: (i, s) => i == s,
  );

  Widget _buildPassingGradeField() => FormBuilderTextField(
    name: 'passing_grade',
    controller: controller.passingGradeController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('passing_grade').toTitleCase()}*',
      hintText: AppHelper.translate('passing_grade').toTitleCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    keyboardType: TextInputType.number,
    validator: FormBuilderValidators.compose([
      FormBuilderValidators.required(errorText: AppHelper.translate('required')),
      FormBuilderValidators.numeric(),
    ]),
  );

  Widget _buildClassSubFormField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('assigned_classes').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      TextButton.icon(
        icon: Icon(Icons.add),
        label: Text(AppHelper.translate('add_class').toSentenceCase()),
        onPressed: () => showClassSelectionDialog(context),
      ),
      SizedBox(height: kSpacing),
      Obx(
        () => Column(
          children: [
            for (var entry in controller.classSchedules.entries)
              Container(
                margin: EdgeInsets.symmetric(vertical: 5),
                padding: EdgeInsets.all(kSpacing),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.02),
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Obx(
                          () {
                            final classModel = controller.classes.firstWhereOrNull((c) => c.id == entry.key);
                            return Text(
                              classModel?.name ?? '...',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: classModel == null ? Theme.of(context).colorScheme.error : null,
                              ),
                            );
                          },
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                EvaIcons.editOutline,
                                color: Theme.of(context).primaryColor,
                                size: 20,
                              ),
                              onPressed: () async {
                                final selectedClass = controller.classes.firstWhere(
                                  (c) => c.id == entry.key,
                                  orElse: () => ClassroomModel(id: entry.key, name: 'Unknown Class (${entry.key})'),
                                );
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ClassTaskConfigScreen(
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
                                      classroom: selectedClass,
                                      initialStartTime: (entry.value['startTime'] as Timestamp?)?.toDate(),
                                      initialEndTime: (entry.value['endTime'] as Timestamp?)?.toDate(),
                                      initialIsGroupTask: entry.value['isGroupTask'] ?? false,
                                      initialGroupCount: entry.value['groupCount'] ?? 0,
                                      initialGroups: List<Map<String, dynamic>>.from(entry.value['groups'] ?? []),
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                EvaIcons.trashOutline,
                                color: Theme.of(context).colorScheme.error,
                                size: 20,
                              ),
                              onPressed: () {
                                controller.classSchedules.remove(entry.key);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: kSpacing / 2),
                    Text(
                      '${AppHelper.translate('schedule').toTitleCase()}: ${AppHelper.dateFormat(timestamp: entry.value['startTime'], format: 'dd MMM yyyy, hh:mm a')} - ${AppHelper.dateFormat(timestamp: entry.value['endTime'], format: 'dd MMM yyyy, hh:mm a')}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                    ),
                    if (entry.value['isGroupTask'] == true) ...[
                      SizedBox(height: kSpacing),
                      Text(
                        AppHelper.translate('group_task').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      SizedBox(height: kSpacing),
                      Text(
                        '${AppHelper.translate('number_of_group').toSentenceCase()}: ${entry.value['groupCount']}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _buildContentField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('task_content').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      CustomTextArea(
        contents: controller.taskContent,

        isEditing: RxBool(false),
        onSaveContent: (content) async {},

        hintText: AppHelper.translate('type_task_content_here'),
      ),
      SizedBox(height: kSpacing),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: Text(
                AppHelper.translate(widget.activity == null ? 'add_task' : 'edit_task').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            body: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                vertical: kSpacing,
                horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
              ),
              child: Container(
                padding: EdgeInsets.symmetric(vertical: kSpacing),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: Padding(
                  padding: EdgeInsets.all(kSpacing),
                  child: FormBuilder(
                    key: controller.formKey,
                    child: StaggeredGrid.count(
                      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                      crossAxisSpacing: kSpacing,
                      mainAxisSpacing: kSpacing * 2,
                      children: [
                        // --- AI Section ---
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: _buildAiGenerationSection(),
                        ),

                        // ------------------
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: FormBuilderTextField(
                            name: 'title',
                            controller: controller.titleController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: '${AppHelper.translate('title').toTitleCase()}*',
                              hintText: AppHelper.translate('title').toTitleCase(),
                            ),
                            style: AppDecoration.inputTextStyle(context),
                            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          ),
                        ),
                        StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),

                        StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPriorityField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPassingGradeField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildAttachmentField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildContentField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildClassSubFormField()),
                        StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildRubricField()),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: Align(
                            alignment: Alignment.topRight,
                            child: DynamicButton(
                              isLoading: controller.isLoading.value,
                              onTap: () => controller.saveData(context),
                              builder: (isHovered) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Remix.save_line, color: Colors.white),
                                  SizedBox(width: 5),
                                  Text(
                                    AppHelper.translate('save').toTitleCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              backgroundColor: Theme.of(context).primaryColor,
                              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (controller.isGeneratingAi.value) LoadingAnimationWidget(),
        ],
      ),
    );
  }
}
