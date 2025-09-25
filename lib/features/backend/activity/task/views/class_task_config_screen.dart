import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/class_task_config_controller.dart';

class ClassTaskConfigScreen extends StatefulWidget {
  final void Function(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
    bool? isGroupTask,
    int? groupCount,
    List<Map<String, dynamic>>? groups,
  })
  onSave;
  final ClassroomModel classroom;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;
  final bool? initialIsGroupTask;
  final int? initialGroupCount;
  final List<Map<String, dynamic>>? initialGroups;

  const ClassTaskConfigScreen({
    super.key,
    required this.onSave,
    required this.classroom,
    this.initialStartTime,
    this.initialEndTime,
    this.initialIsGroupTask,
    this.initialGroupCount,
    this.initialGroups,
  });

  @override
  State<ClassTaskConfigScreen> createState() => _ClassTaskConfigScreenState();
}

class _ClassTaskConfigScreenState extends State<ClassTaskConfigScreen> {
  final formKey = GlobalKey<FormBuilderState>();
  late final ClassTaskConfigController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ClassTaskConfigController(
        classId: widget.classroom.id!,
        context: context,
        initialStartTime: widget.initialStartTime,
        initialEndTime: widget.initialEndTime,
        initialIsGroupTask: widget.initialIsGroupTask,
        initialGroupCount: widget.initialGroupCount,
        initialGroups: widget.initialGroups,
      ),
    );
  }

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    Get.delete<ClassTaskConfigController>();
  }

  Future<void> _showGroupSelectionDialog(UserModel student) async {
    if (controller.groupCount.value == 0) {
      AppSnackbar.error(context, AppHelper.translate('set_group_count_first'));
      return;
    }
    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate('assign_to_group').toTitleCase()),
        content: SingleChildScrollView(
          child: Column(
            children: [
              for (int index = 0; index < controller.groupCount.value; index++)
                ListTile(
                  title: Text(AppHelper.translate('group_x').toSentenceCase() + ' ${index + 1}'),
                  onTap: () {
                    controller.assignStudentToGroup(index, student.id!);
                    Navigator.pop(ctx);
                  },
                ),
            ],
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

  bool _isStudentAssigned(String studentId) {
    return controller.groups.any((Map<String, dynamic> g) => (g['studentIds'] as List<dynamic>).contains(studentId));
  }

  Widget _buildGroupColumn(int groupIndex) => Obx(
    () {
      if (groupIndex >= controller.groups.length) {
        return SizedBox.shrink();
      }
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Column(
          children: [
            Text(
              AppHelper.translate('group_x').toSentenceCase() + ' ${groupIndex + 1}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            ...(controller.groups[groupIndex]['studentIds'] as List<dynamic>? ?? []).map((studentId) {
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
                  if (controller.groups[groupIndex]['leaderId'] == studentId)
                    IconButton(
                      icon: Icon(Icons.star, size: 16, color: Theme.of(context).primaryColor),
                      onPressed: null,
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.star_border, size: 16),
                      onPressed: () {
                        controller.setGroupLeader(groupIndex, studentId);
                      },
                    ),
                  IconButton(
                    icon: Icon(Icons.remove_circle, size: 16, color: Theme.of(context).colorScheme.error),
                    onPressed: () {
                      controller.removeStudentFromGroup(groupIndex, studentId);
                    },
                  ),
                ],
              );
            }).toList(),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.initialStartTime == null ? 'configure_class' : 'edit_class_config') + ' ${widget.classroom.name ?? ''}',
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
                key: formKey,
                child: StaggeredGrid.count(
                  crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                  crossAxisSpacing: kSpacing,
                  mainAxisSpacing: kSpacing * 2,
                  children: [
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderDateTimePicker(
                        name: 'start_time',
                        initialValue: widget.initialStartTime,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('start_time').toTitleCase(),
                          hintText: AppHelper.translate('select_start_time').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        onChanged: (value) => controller.startTime.value = value,
                        validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderDateTimePicker(
                        name: 'end_time',
                        initialValue: widget.initialEndTime,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('end_time').toTitleCase(),
                          hintText: AppHelper.translate('select_end_time').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        onChanged: (value) => controller.endTime.value = value,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          (value) {
                            if (value != null && controller.startTime.value != null && value.isBefore(controller.startTime.value!)) {
                              return AppHelper.translate('end_time_must_be_after_start_time');
                            }
                            return null;
                          },
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: FormBuilderCheckbox(
                        name: 'is_group_task',
                        title: Text(AppHelper.translate('is_group_task').toSentenceCase()),
                        initialValue: controller.isGroupTask.value,
                        onChanged: (value) {
                          controller.isGroupTask.value = value ?? false;
                          if (!controller.isGroupTask.value) {
                            controller.groupCount.value = 0;
                            controller.groupCountController.text = '0';
                            controller.groups.clear();
                            controller.groups.refresh();
                          }
                          controller.initializeGroups();
                        },
                      ),
                    ),
                    if (controller.isGroupTask.value) ...[
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Row(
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
                                style: AppDecoration.inputTextStyle(context),
                                keyboardType: TextInputType.number,
                                validator: FormBuilderValidators.compose([
                                  FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                  FormBuilderValidators.numeric(),
                                  FormBuilderValidators.min(1, errorText: AppHelper.translate('group_count_must_be_positive')),
                                ]),
                              ),
                            ),
                            SizedBox(width: kSpacing),
                            DynamicButton(
                              onTap: controller.groupCount.value > 0 ? () => controller.autoArrangeGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                              builder: (isHovered) => Text(
                                AppHelper.translate('auto_arrange').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: controller.groupCount.value > 0 ? Theme.of(context).primaryColor : Colors.grey,
                              hoverColor: controller.groupCount.value > 0 ? Theme.of(context).primaryColor.withOpacity(0.8) : Colors.grey.withOpacity(0.8),
                              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            SizedBox(width: kSpacing),
                            DynamicButton(
                              onTap: controller.groupCount.value > 0 ? () => controller.resetGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                              builder: (isHovered) => Text(
                                AppHelper.translate('reset').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: controller.groupCount.value > 0 ? Theme.of(context).colorScheme.error : Colors.grey,
                              hoverColor: controller.groupCount.value > 0 ? Theme.of(context).colorScheme.error.withOpacity(0.8) : Colors.grey.withOpacity(0.8),
                              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ],
                        ),
                      ),
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('group_division').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: kSpacing),
                            Obx(
                              () => StaggeredGrid.count(
                                crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 3 : 2,
                                crossAxisSpacing: kSpacing,
                                mainAxisSpacing: kSpacing,
                                children: [
                                  for (int index = 0; index < controller.groupCount.value; index++)
                                    StaggeredGridTile.fit(
                                      crossAxisCellCount: 1,
                                      child: DragTarget<UserModel>(
                                        onAccept: (student) {
                                          controller.assignStudentToGroup(index, student.id!);
                                        },
                                        builder: (context, candidateData, rejectedData) => _buildGroupColumn(index),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(height: kSpacing),
                            Text(
                              AppHelper.translate('unassigned_students').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: kSpacing),
                            Obx(
                              () => Wrap(
                                spacing: kSpacing,
                                runSpacing: kSpacing,
                                children: controller.classMembers
                                    .where((student) => !_isStudentAssigned(student.id!))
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
                                            onDragStarted: controller.groupCount.value == 0 ? () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')) : null,
                                          ),
                                          SizedBox(width: 5),
                                          IconButton(
                                            icon: Icon(
                                              Remix.add_line,
                                              size: 16,
                                              color: controller.groupCount.value > 0 ? null : Colors.grey,
                                            ),
                                            onPressed: controller.groupCount.value > 0 ? () => _showGroupSelectionDialog(student) : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                                          ),
                                        ],
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: DynamicButton(
                          onTap: () {
                            if (formKey.currentState!.saveAndValidate()) {
                              if (controller.isGroupTask.value && controller.groupCount.value == 0) {
                                AppSnackbar.error(context, AppHelper.translate('group_count_required'));
                                return;
                              }
                              widget.onSave(
                                widget.classroom.id!,
                                startTime: controller.startTime.value != null ? Timestamp.fromDate(controller.startTime.value!) : null,
                                endTime: controller.endTime.value != null ? Timestamp.fromDate(controller.endTime.value!) : null,
                                isGroupTask: controller.isGroupTask.value,
                                groupCount: controller.groupCount.value,
                                groups: controller.groups,
                              );
                              Navigator.pop(context);
                            }
                          },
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
}
