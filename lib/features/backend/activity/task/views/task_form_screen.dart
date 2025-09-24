import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../controllers/task_form_controller.dart';
import 'package:skulhub/constans/app_constants.dart';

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
    final formKey = GlobalKey<FormBuilderState>();

    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate('select_class').toTitleCase()),
        content: SingleChildScrollView(
          child: FormBuilder(
            key: formKey,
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
                  //validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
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
              if (formKey.currentState!.saveAndValidate() && selectedClass.value != null) {
                Navigator.pop(ctx);
                await _showDateTimePickerDialog(context, selectedClass.value!);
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

  Future<void> _showDateTimePickerDialog(
    BuildContext context,
    ClassroomModel selectedClass, {
    DateTime? initialStartTime,
    DateTime? initialEndTime,
  }) async {
    final startTime = Rxn<DateTime>(initialStartTime);
    final endTime = Rxn<DateTime>(initialEndTime);
    final formKey = GlobalKey<FormBuilderState>();

    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${AppHelper.translate(initialStartTime == null ? 'select_schedule_for_class' : 'edit_schedule_for_class').toTitleCase()} ${selectedClass.name ?? ''}',
        ),
        content: SingleChildScrollView(
          child: FormBuilder(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FormBuilderDateTimePicker(
                  name: 'start_time',
                  initialValue: initialStartTime,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: AppHelper.translate('start_time').toTitleCase(),
                    hintText: AppHelper.translate('select_start_time').toSentenceCase(),
                  ),
                  onChanged: (value) {
                    startTime.value = value;
                  },
                  validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                ),
                SizedBox(height: kSpacing),
                FormBuilderDateTimePicker(
                  name: 'end_time',
                  initialValue: initialEndTime,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: AppHelper.translate('end_time').toTitleCase(),
                    hintText: AppHelper.translate('select_end_time').toSentenceCase(),
                  ),
                  onChanged: (value) {
                    endTime.value = value;
                  },
                  validator: FormBuilderValidators.compose([
                    FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    (value) {
                      if (value != null && startTime.value != null && value.isBefore(startTime.value!)) {
                        return AppHelper.translate('end_time_must_be_after_start_time');
                      }
                      return null;
                    },
                  ]),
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
            onPressed: () {
              if (formKey.currentState!.saveAndValidate()) {
                controller.setClassSchedule(
                  selectedClass.id!,
                  startTime: Timestamp.fromDate(startTime.value!),
                  endTime: Timestamp.fromDate(endTime.value!),
                );
                if (initialStartTime == null) {
                  controller.loadClassMembers(selectedClass.id!);
                }
                Navigator.pop(ctx);
              }
            },
            child: Text(AppHelper.translate('save').toTitleCase()),
          ),
        ],
      ),
      alignment: Alignment.center,
    );
  }

  Future<void> _showGroupSelectionDialog(UserModel student, String classId) async {
    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate('assign_to_group').toTitleCase()),
        content: SingleChildScrollView(
          child: Column(
            children: List.generate(
              controller.groupCount.value,
              (index) => ListTile(
                title: Text(AppHelper.translate('group_x', args: ['${index + 1}'])),
                onTap: () {
                  controller.assignStudentToGroup(classId, index, student.id!);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
        ],
      ),
      alignment: Alignment.center,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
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
                    StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildModuleField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildLearningUnitField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField()),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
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
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPriorityField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPassingGradeField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildClassScheduleField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildGroupAssignmentField()),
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
    );
  }

  Widget _buildModuleField() => DropdownSearchFieldWidget<Module>(
    labelText: '${AppHelper.translate('module').toTitleCase()}*',
    hintText: AppHelper.translate('select_module').toSentenceCase(),
    selectedValue: controller.selectedModule.value,
    asyncItems: (filter) async => controller.modules,
    itemAsString: (Module item) => item.title ?? 'Unknown Module',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_module').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (module) async {
      controller.selectedModule.value = module;
      controller.selectedLearningUnit.value = null;
      await controller.loadLearningUnits();
      await controller.loadClasses();
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildLearningUnitField() => Obx(
    () => DropdownSearchFieldWidget<LearningUnit>(
      labelText: '${AppHelper.translate('learning_unit').toTitleCase()}*',
      hintText: AppHelper.translate('select_learning_unit').toSentenceCase(),
      selectedValue: controller.selectedLearningUnit.value,
      asyncItems: (filter) async => controller.learningUnits,
      itemAsString: (LearningUnit item) => item.title ?? 'Unknown Learning Unit',
      dropdownBuilder: (context, selectedItem) => Text(
        selectedItem?.title ?? AppHelper.translate('select_learning_unit').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (unit) {
        controller.selectedLearningUnit.value = unit;
      },
      compareFn: (i, s) => i.id == s.id,
    ),
  );

  Widget _buildImageField() => Column(
    children: [
      Text(
        AppHelper.translate('image').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      ImageFieldWidget(
        imageUrl: controller.imageUrl.value,
        fileImage: controller.fileImage.value,
        width: 100,
        height: 100,
        borderRadius: 10,
        onTap: () => AppModal.show(
          context: context,
          builder: (ctx) => ImagePickerSheet(
            cameraTap: () async {
              Navigator.pop(ctx);
              var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
              if (getImage != null) {
                controller.fileImage.value = getImage;
                controller.addImageContent();
              }
            },
            galleryTap: () async {
              Navigator.pop(ctx);
              var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
              if (getImage != null) {
                controller.fileImage.value = getImage;
                controller.addImageContent();
              }
            },
          ),
          alignment: Alignment.bottomCenter,
        ),
      ),
    ],
  );

  Widget _buildRubricField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('rubric').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      Obx(
        () => Column(
          children: controller.rubricItems.map((item) {
            int index = controller.rubricItems.indexOf(item);
            return Padding(
              padding: EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: FormBuilderTextField(
                      name: 'criterion_$index',
                      controller: item['criterion'],
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: index == 0 ? AppHelper.translate('criterion').toTitleCase() : '',
                        hintText: AppHelper.translate('criterion').toTitleCase(),
                      ),
                      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    ),
                  ),
                  SizedBox(width: kSpacing),
                  SizedBox(
                    width: 100,
                    child: FormBuilderTextField(
                      name: 'points_$index',
                      controller: item['points'],
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: index == 0 ? AppHelper.translate('points').toTitleCase() : '',
                        hintText: AppHelper.translate('points').toTitleCase(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: FormBuilderValidators.compose([
                        FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        FormBuilderValidators.numeric(),
                      ]),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
                    onPressed: () => controller.removeRubricItem(item),
                  ),
                ],
              ),
            );
          }).toList(),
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
    keyboardType: TextInputType.number,
    validator: FormBuilderValidators.compose([
      FormBuilderValidators.required(errorText: AppHelper.translate('required')),
      FormBuilderValidators.numeric(),
    ]),
  );

  Widget _buildClassScheduleField() => Column(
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
          children: controller.classSchedules.entries.map((entry) {
            final classId = entry.key;
            final schedule = entry.value;
            final className = controller.classes
                .firstWhere(
                  (c) => c.id == classId,
                  orElse: () => ClassroomModel(name: 'Unknown Class'),
                )
                .name;
            return ListTile(
              title: Text(
                '$className: ${AppHelper.dateFormat(timestamp: schedule['startTime'], format: 'dd MMM yyyy, hh:mm a')} - ${AppHelper.dateFormat(timestamp: schedule['endTime'], format: 'dd MMM yyyy, hh:mm a')}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit, color: Theme.of(context).primaryColor),
                    onPressed: () {
                      final selectedClass = controller.classes.firstWhere(
                        (c) => c.id == classId,
                        orElse: () => ClassroomModel(name: 'Unknown Class'),
                      );
                      _showDateTimePickerDialog(
                        context,
                        selectedClass,
                        initialStartTime: (schedule['startTime'] as Timestamp?)?.toDate(),
                        initialEndTime: (schedule['endTime'] as Timestamp?)?.toDate(),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
                    onPressed: () {
                      controller.classSchedules.remove(classId);
                      controller.taskGroups.clear();
                      controller.loadClassMembers('');
                    },
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    ],
  );

  Widget _buildGroupAssignmentField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('group_assignments').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      Obx(
        () => FormBuilderCheckbox(
          name: 'is_group_task',
          title: Text(AppHelper.translate('is_group_task').toSentenceCase()),
          initialValue: controller.isGroupTask.value,
          onChanged: (value) {
            controller.isGroupTask.value = value ?? false;
            if (!controller.isGroupTask.value) {
              controller.taskGroups.clear();
              controller.groupCount.value = 0;
              controller.groupCountController.text = '';
            }
          },
        ),
      ),
      if (controller.isGroupTask.value && controller.classSchedules.isNotEmpty) ...[
        SizedBox(height: kSpacing),
        Row(
          children: [
            Expanded(
              child: FormBuilderTextField(
                name: 'group_count',
                controller: controller.groupCountController,
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: AppHelper.translate('number_of_groups').toTitleCase(),
                  hintText: AppHelper.translate('enter_number_of_groups').toSentenceCase(),
                ),
                keyboardType: TextInputType.number,
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  FormBuilderValidators.numeric(),
                ]),
                onChanged: (value) {
                  int? count = int.tryParse(value ?? '0');
                  if (count != null && count > 0) {
                    controller.groupCount.value = count;
                    controller.initializeGroups(controller.classSchedules.keys.first);
                  }
                },
              ),
            ),
            SizedBox(width: kSpacing),
            DynamicButton(
              onTap: () => controller.autoArrangeGroups(controller.classSchedules.keys.first),
              builder: (isHovered) => Text(
                AppHelper.translate('auto_arrange').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
              borderRadius: BorderRadius.circular(5),
            ),
          ],
        ),
        SizedBox(height: kSpacing),
        Obx(
          () => Column(
            children: controller.classSchedules.keys.map((classId) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    controller.classes
                            .firstWhere(
                              (c) => c.id == classId,
                              orElse: () => ClassroomModel(name: 'Unknown Class'),
                            )
                            .name ??
                        'Unknown Class',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: kSpacing),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      int crossAxisCount = ResponsiveBuilder.isMobile(context) ? 2 : 6;
                      return StaggeredGrid.count(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        children: List.generate(
                          controller.groupCount.value,
                          (index) => StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DragTarget<UserModel>(
                              onAccept: (student) {
                                controller.assignStudentToGroup(classId, index, student.id!);
                              },
                              builder: (context, candidateData, rejectedData) => _buildGroupColumn(classId, index),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: kSpacing),
                  Text(
                    AppHelper.translate('unassigned_students').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: kSpacing),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: controller.classMembers
                        .where((student) => !controller.taskGroups.any((g) => g['studentIds'].contains(student.id)))
                        .map(
                          (student) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Draggable<UserModel>(
                                data: student,
                                feedback: Material(
                                  elevation: 4,
                                  child: Chip(label: Text(student.name ?? '')),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.5,
                                  child: Chip(label: Text(student.name ?? '')),
                                ),
                                child: Chip(label: Text(student.name ?? '')),
                              ),
                              SizedBox(width: 5),
                              IconButton(
                                icon: Icon(Icons.add, size: 16),
                                onPressed: () => _showGroupSelectionDialog(student, classId),
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    ],
  );

  Widget _buildGroupColumn(String classId, int groupIndex) => Obx(
    () => Container(
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        children: [
          Text(
            AppHelper.translate('group_x', args: ['${groupIndex + 1}']),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 5),
          ...controller.taskGroups[groupIndex]['studentIds'].map((studentId) {
            UserModel? student = controller.classMembers.firstWhere(
              (s) => s.id == studentId,
              orElse: () => UserModel(id: '', name: 'Unknown'),
            );
            return Row(
              children: [
                Expanded(
                  child: Text(
                    student.name ?? '',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (controller.taskGroups[groupIndex]['leaderId'] == studentId)
                  IconButton(
                    icon: Icon(Icons.star, size: 16, color: Theme.of(context).primaryColor),
                    onPressed: null,
                  )
                else
                  IconButton(
                    icon: Icon(Icons.star_border, size: 16),
                    onPressed: () {
                      controller.setGroupLeader(classId, groupIndex, studentId);
                    },
                  ),
                IconButton(
                  icon: Icon(Icons.remove_circle, size: 16, color: Theme.of(context).colorScheme.error),
                  onPressed: () {
                    controller.removeStudentFromGroup(classId, groupIndex, studentId);
                  },
                ),
              ],
            );
          }).toList(),
        ],
      ),
    ),
  );
}
