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
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import '../controllers/task_form_controller.dart';
import 'package:skulhub/constans/app_constants.dart';

class TaskFormScreen extends StatefulWidget {
  final Activity? activity;
  const TaskFormScreen({super.key, this.activity});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  late TaskFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TaskFormController(activity: widget.activity, context: context));
  }

  @override
  void dispose() {
    Get.delete<TaskFormController>();
    super.dispose();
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
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildContentField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildImageField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildRubricField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPriorityField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildPassingGradeField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildTeacherField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildClassScheduleField()),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildGroupAssignmentField()),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContentField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('content').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      // Container(
      //   decoration: BoxDecoration(
      //     border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
      //     borderRadius: BorderRadius.circular(5),
      //   ),
      //   child: QuillEditor.basic(
      //     configurations: QuillEditorConfigurations(
      //       controller: controller.quillController,
      //       placeholder: AppHelper.translate('enter_task_content').toSentenceCase(),
      //     ),
      //   ),
      // ),
      SizedBox(height: kSpacing),
      DynamicButton(
        onTap: controller.addContent,
        builder: (isHovered) => Text(
          AppHelper.translate('add_content').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
        backgroundColor: Theme.of(context).primaryColor,
        hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
        padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
        borderRadius: BorderRadius.circular(5),
      ),
      SizedBox(height: kSpacing),
      Obx(
        () => Column(
          children: controller.taskContent.map((content) {
            return CustomContentWidget(data: content);
          }).toList(),
        ),
      ),
    ],
  );

  Widget _buildImageField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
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

  Widget _buildTeacherField() => Obx(
    () => DropdownSearchFieldWidget<UserModel>(
      labelText: '${AppHelper.translate('teacher').toTitleCase()}*',
      hintText: AppHelper.translate('select_teacher').toSentenceCase(),
      selectedValue: controller.selectedTeacher.value,
      asyncItems: (filter) async => controller.fetchTeachers(),
      itemAsString: (item) => item.name ?? '',
      dropdownBuilder: (context, selectedItem) => Text(
        selectedItem?.name ?? AppHelper.translate('select_teacher').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (item) => controller.selectedTeacher.value = item,
      compareFn: (i, s) => i.id == s.id,
    ),
  );

  Widget _buildClassScheduleField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('class_schedules').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      SizedBox(height: kSpacing),
      DropdownSearchFieldWidget<ClassroomModel>(
        labelText: AppHelper.translate('select_class').toTitleCase(),
        hintText: AppHelper.translate('select_class').toSentenceCase(),
        selectedValue: null,
        asyncItems: (filter) async => controller.classes,
        itemAsString: (item) => item.name ?? 'Unknown Class',
        dropdownBuilder: (context, selectedItem) => Text(
          AppHelper.translate('select_class').toSentenceCase(),
          style: AppDecoration.inputTextStyle(context),
        ),
        onChanged: (item) async {
          if (item != null) {
            controller.selectedClassId.value = item.id!;
            await controller.loadClassMembers(item.id!);
          }
        },
        compareFn: (i, s) => i.id == s.id,
      ),
      SizedBox(height: kSpacing),
      if (controller.selectedClassId.value.isNotEmpty) ...[
        FormBuilderDateTimePicker(
          name: 'start_time_${controller.selectedClassId.value}',
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('start_time').toTitleCase(),
            hintText: AppHelper.translate('select_start_time').toSentenceCase(),
          ),
          initialValue: controller.classSchedules[controller.selectedClassId.value]?['startTime']?.toDate(),
          onChanged: (value) {
            if (value != null) {
              controller.setClassSchedule(controller.selectedClassId.value, startTime: Timestamp.fromDate(value));
            }
          },
        ),
        SizedBox(height: kSpacing),
        FormBuilderDateTimePicker(
          name: 'end_time_${controller.selectedClassId.value}',
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('end_time').toTitleCase(),
            hintText: AppHelper.translate('select_end_time').toSentenceCase(),
          ),
          initialValue: controller.classSchedules[controller.selectedClassId.value]?['endTime']?.toDate(),
          onChanged: (value) {
            if (value != null) {
              controller.setClassSchedule(controller.selectedClassId.value, endTime: Timestamp.fromDate(value));
            }
          },
        ),
      ],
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
              trailing: IconButton(
                icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
                onPressed: () {
                  controller.classSchedules.remove(classId);
                  controller.taskGroups.remove(classId); // Remove associated groups
                },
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
          onChanged: (value) => controller.isGroupTask.value = value ?? false,
        ),
      ),
      if (controller.isGroupTask.value && controller.selectedClassId.value.isNotEmpty) ...[
        SizedBox(height: kSpacing),
        FormBuilderTextField(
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
            controller.groupCount.value = int.tryParse(value ?? '0') ?? 0;
            controller.updateGroups();
          },
        ),
        SizedBox(height: kSpacing),
        Obx(
          () => Column(
            children: controller.groups.map((group) {
              final index = controller.groups.indexOf(group);
              return ExpansionTile(
                title: Text(AppHelper.translate('group_x', args: ['${index + 1}'])),
                children: [
                  ...controller.classMembers.map((student) {
                    final isSelected = (group['studentIds'] as List<String>).contains(student.id);
                    return CheckboxListTile(
                      title: Text(student.name ?? student.id!),
                      value: isSelected,
                      onChanged: (value) {
                        if (value == true) {
                          controller.addStudentToGroup(controller.selectedClassId.value, index, student.id!);
                        } else {
                          controller.removeStudentFromGroup(controller.selectedClassId.value, index, student.id!);
                        }
                      },
                    );
                  }).toList(),
                  ListTile(
                    title: Text(AppHelper.translate('select_leader').toSentenceCase()),
                    trailing: DropdownSearchFieldWidget<String>(
                      compareFn: (i, s) => i == s,
                      labelText: AppHelper.translate('select_leader').toSentenceCase(),
                      hintText: AppHelper.translate('select_leader').toSentenceCase(),
                      selectedValue: group['leaderId'],
                      asyncItems: (filter) async => group['studentIds'],
                      itemAsString: (id) =>
                          controller.classMembers
                              .firstWhere(
                                (s) => s.id == id,
                                orElse: () => UserModel(id: '', name: 'None'),
                              )
                              .name ??
                          id,
                      dropdownBuilder: (context, selectedItem) => Text(
                        controller.classMembers
                                .firstWhere(
                                  (s) => s.id == selectedItem,
                                  orElse: () => UserModel(id: '', name: 'None'),
                                )
                                .name ??
                            'None',
                        style: AppDecoration.inputTextStyle(context),
                      ),
                      onChanged: (id) => controller.setGroupLeader(controller.selectedClassId.value, index, id!),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    ],
  );
}
