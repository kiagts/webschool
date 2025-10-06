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
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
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
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        title: Text(
          AppHelper.translate('assign_to_group').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            children: [
              for (int index = 0; index < controller.groupCount.value; index++)
                ListTile(
                  title: Text(
                    '${AppHelper.translate('group').toSentenceCase()} ${index + 1}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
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
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Column(
          children: [
            Text(
              '${AppHelper.translate('group').toSentenceCase()} ${groupIndex + 1}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 5),
            ...(controller.groups[groupIndex]['studentIds'] as List<dynamic>? ?? []).map((studentId) {
              UserModel? student = controller.classMembers.firstWhereOrNull((s) => s.id == studentId);
              return Row(
                children: [
                  ImageWidget(
                    imageUrl: student?.image ?? '',
                    height: 30,
                    width: 30,
                    initialFontSize: 12,
                    borderRadius: 30,
                    initial: AppHelper.getInitials(student?.name ?? AppHelper.generateRandomString(2)),
                    bgColor: AppHelper.getBgImageColor(student?.id ?? AppHelper.generateRandomString(5)),
                  ),
                  SizedBox(width: kSpacing),
                  Expanded(
                    child: Text(
                      student?.name ?? AppHelper.translate('student').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (controller.groups[groupIndex]['leaderId'] == studentId)
                    IconButton(
                      icon: Icon(Icons.star, size: 22, color: Colors.amber),
                      onPressed: null,
                    )
                  else
                    IconButton(
                      icon: Icon(
                        Icons.star_border,
                        size: 22,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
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
            }),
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
            '${AppHelper.translate(widget.initialStartTime == null ? 'configure_class' : 'edit_class_config').toTitleCase()} ${widget.classroom.name ?? ''}',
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
                            SizedBox(width: kSpacing / 2),
                            DynamicButton(
                              onTap: controller.groupCount.value > 0 ? () => controller.autoArrangeGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                              builder: (isHovered) => Text(
                                AppHelper.translate('auto_arrange').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              backgroundColor: controller.groupCount.value > 0 ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                              hoverColor: controller.groupCount.value > 0 ? Theme.of(context).primaryColor.withOpacity(0.8) : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
                              borderRadius: BorderRadius.circular(5),
                              minimumSize: Size(55, 55),
                            ),
                            SizedBox(width: kSpacing / 2),
                            DynamicButton(
                              onTap: controller.groupCount.value > 0 ? () => controller.resetGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                              builder: (isHovered) => Text(
                                AppHelper.translate('reset').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              backgroundColor: controller.groupCount.value > 0 ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                              hoverColor: controller.groupCount.value > 0 ? Theme.of(context).colorScheme.error.withOpacity(0.8) : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
                              borderRadius: BorderRadius.circular(5),
                              minimumSize: Size(55, 55),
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
                                crossAxisCount: ResponsiveBuilder.isDesktop(context)
                                    ? 3
                                    : ResponsiveBuilder.isTablet(context)
                                    ? 2
                                    : 1,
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
                                      (student) => Draggable<UserModel>(
                                        data: student,
                                        feedback: studentDraggableItem(student),
                                        childWhenDragging: studentDraggableItem(student),
                                        onDragStarted: controller.groupCount.value == 0 ? () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')) : null,
                                        child: studentDraggableItem(student),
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

  Widget studentDraggableItem(UserModel student) => Container(
    padding: EdgeInsets.symmetric(horizontal: kSpacing),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Text(student.name ?? '', style: Theme.of(context).textTheme.bodyMedium),
        IconButton(
          icon: Icon(
            Remix.add_line,
            size: 16,
            color: controller.groupCount.value > 0 ? null : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
          ),
          onPressed: controller.groupCount.value > 0 ? () => _showGroupSelectionDialog(student) : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
        ),
      ],
    ),
  );
}
