import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/activity_form_controller.dart';

class ActivityFormScreen extends StatefulWidget {
  final String studyProgramId;
  final String? activityId;

  const ActivityFormScreen({super.key, required this.studyProgramId, this.activityId});

  @override
  State<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends State<ActivityFormScreen> {
  ActivityFormController get controller => Get.put(
    ActivityFormController(studyProgramId: widget.studyProgramId, activityId: widget.activityId),
    tag: widget.activityId ?? 'xxx',
  );

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ActivityFormController>(tag: widget.activityId ?? 'xxx');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activityId == null ? 'add_activity' : 'edit_activity').toTitleCase(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        body: controller.firstLoading.value
            ? const LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('type').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: controller.typeController.value.isEmpty ? null : controller.typeController.value,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('type').toTitleCase(),
                            hintText: AppHelper.translate('select_type').toTitleCase(),
                          ),
                          items: ['lesson', 'quiz', 'task', 'final_quiz', 'final_task', 'lesson_plan'].map((type) {
                            return DropdownMenuItem<String>(
                              value: type,
                              child: Text(AppHelper.translate(type).toTitleCase() ?? type),
                            );
                          }).toList(),
                          onChanged: (value) {
                            controller.typeController.value = value ?? '';
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('module').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: controller.selectedModuleId.value.isEmpty ? null : controller.selectedModuleId.value,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('module').toTitleCase(),
                            hintText: AppHelper.translate('select_module').toTitleCase(),
                          ),
                          items: [
                            DropdownMenuItem<String>(value: '', child: Text(AppHelper.translate('none').toTitleCase() ?? 'None')),
                            ...controller.modules.map((module) {
                              return DropdownMenuItem<String>(
                                value: module['id'],
                                child: Text(module['title'] ?? 'Unknown Module'),
                              );
                            }).toList(),
                          ],
                          onChanged: (value) {
                            controller.selectedModuleId.value = value ?? '';
                            controller.selectedUnitId.value = ''; // Reset unit when module changes
                            controller.loadUnits();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('unit').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: controller.selectedUnitId.value.isEmpty ? null : controller.selectedUnitId.value,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('unit').toTitleCase(),
                            hintText: AppHelper.translate('select_unit').toTitleCase(),
                          ),
                          items: [
                            DropdownMenuItem<String>(value: '', child: Text(AppHelper.translate('none').toTitleCase() ?? 'None')),
                            ...controller.units.map((unit) {
                              return DropdownMenuItem<String>(
                                value: unit['id'],
                                child: Text(unit['title'] ?? 'Unknown Unit'),
                              );
                            }).toList(),
                          ],
                          onChanged: (value) {
                            controller.selectedUnitId.value = value ?? '';
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('assigned_class').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: controller.selectedClassId.value.isEmpty ? null : controller.selectedClassId.value,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('assigned_class').toTitleCase(),
                            hintText: AppHelper.translate('select_class').toTitleCase(),
                          ),
                          items: [
                            DropdownMenuItem<String>(value: '', child: Text(AppHelper.translate('none').toTitleCase() ?? 'None')),
                            ...controller.classes.map((c) {
                              return DropdownMenuItem<String>(
                                value: c['id'],
                                child: Text(c['name'] ?? 'Unknown Class'),
                              );
                            }).toList(),
                          ],
                          onChanged: (value) {
                            controller.selectedClassId.value = value ?? '';
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    TextField(
                      controller: controller.titleController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('title').toTitleCase(),
                        hintText: AppHelper.translate('enter_activity_title').toTitleCase(),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    TextField(
                      controller: controller.orderController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('order').toTitleCase(),
                        hintText: AppHelper.translate('enter_order').toTitleCase(),
                      ),
                      keyboardType: TextInputType.number,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('content').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: kSpacing),
                        ...controller.contentController.asMap().entries.map((entry) {
                          final index = entry.key;
                          return Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: TextEditingController(text: controller.contentController[index]),
                                  onChanged: (value) => controller.contentController[index] = value,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: '${AppHelper.translate('content')} ${index + 1}',
                                    hintText: AppHelper.translate('enter_content').toTitleCase() ?? 'Enter content...',
                                  ),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => controller.removeContent(index),
                                tooltip: AppHelper.translate('remove').toTitleCase(),
                              ),
                            ],
                          );
                        }).toList(),
                        const SizedBox(height: kSpacing),
                        ElevatedButton.icon(
                          onPressed: controller.isLoading.value ? null : controller.addContent,
                          icon: const Icon(Icons.add),
                          label: Text(AppHelper.translate('add_content').toTitleCase() ?? 'Add Content'),
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    Obx(
                      () => controller.typeController.value.contains('quiz')
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('quiz_settings').toSentenceCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                TextField(
                                  controller: controller.quizDurationController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('duration').toTitleCase(),
                                    hintText: AppHelper.translate('enter_duration_minutes').toTitleCase(),
                                  ),
                                  keyboardType: TextInputType.number,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                TextField(
                                  controller: controller.quizQuestionsToShowController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('questions_to_show').toTitleCase(),
                                    hintText: AppHelper.translate('enter_questions_to_show').toTitleCase(),
                                  ),
                                  keyboardType: TextInputType.number,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                SwitchListTile(
                                  title: Text(AppHelper.translate('random_questions').toSentenceCase()),
                                  value: controller.quizIsRandom.value,
                                  onChanged: (value) => controller.quizIsRandom.value = value,
                                ),
                                const SizedBox(height: kSpacing),
                                DropdownButtonFormField<String>(
                                  value: controller.quizTimerMode.value,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('timer_mode').toTitleCase(),
                                    hintText: AppHelper.translate('select_timer_mode').toTitleCase(),
                                  ),
                                  items: ['quiz', 'question'].map((mode) {
                                    return DropdownMenuItem<String>(
                                      value: mode,
                                      child: Text(AppHelper.translate(mode).toTitleCase() ?? mode),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    controller.quizTimerMode.value = value ?? 'quiz';
                                  },
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                    Obx(
                      () => controller.typeController.value.contains('task')
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('task_settings').toSentenceCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                SwitchListTile(
                                  title: Text(AppHelper.translate('is_group_task').toSentenceCase()),
                                  value: controller.taskIsGroupTask.value,
                                  onChanged: (value) => controller.taskIsGroupTask.value = value,
                                ),
                                const SizedBox(height: kSpacing),
                                TextField(
                                  controller: controller.taskSubmissionTypeController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('submission_type').toTitleCase(),
                                    hintText: AppHelper.translate('enter_submission_type').toTitleCase(),
                                  ),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                TextField(
                                  controller: controller.taskMaxFileSizeController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('max_file_size').toTitleCase(),
                                    hintText: AppHelper.translate('enter_max_file_size').toTitleCase(),
                                  ),
                                  keyboardType: TextInputType.number,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('allowed_file_types').toSentenceCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...controller.taskAllowedFileTypes.map((fileType) {
                                      return Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: TextEditingController(text: fileType),
                                              onChanged: (value) {
                                                final index = controller.taskAllowedFileTypes.indexOf(fileType);
                                                controller.taskAllowedFileTypes[index] = value;
                                              },
                                              decoration: AppDecoration.customInputDecoration(
                                                context,
                                                labelText: AppHelper.translate('file_type').toTitleCase(),
                                                hintText: AppHelper.translate('enter_file_type').toTitleCase(),
                                              ),
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                color: Theme.of(context).colorScheme.onSurface,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                                            onPressed: () => controller.taskAllowedFileTypes.remove(fileType),
                                            tooltip: AppHelper.translate('remove').toTitleCase(),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                    const SizedBox(height: kSpacing),
                                    ElevatedButton.icon(
                                      onPressed: controller.isLoading.value ? null : () => controller.taskAllowedFileTypes.add(''),
                                      icon: const Icon(Icons.add),
                                      label: Text(AppHelper.translate('add_file_type').toTitleCase() ?? 'Add File Type'),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: kSpacing),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('lock_settings').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...controller.lockSettingsByClass.entries.map((entry) {
                          final classId = entry.key;
                          final lockSettings = entry.value;
                          return Row(
                            children: [
                              Expanded(
                                child: Text(
                                  controller.classes.firstWhere((c) => c['id'] == classId, orElse: () => {'name': 'Unknown Class'})['name'],
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                              Switch(
                                value: lockSettings.isLocked,
                                onChanged: (value) {
                                  controller.lockSettingsByClass[classId] = lockSettings.copyWith(isLocked: value);
                                },
                              ),
                            ],
                          );
                        }).toList(),
                        const SizedBox(height: kSpacing),
                        DropdownButtonFormField<String>(
                          value: null,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('add_lock_for_class').toTitleCase(),
                            hintText: AppHelper.translate('select_class').toTitleCase(),
                          ),
                          items: controller.classes.where((c) => !controller.lockSettingsByClass.containsKey(c['id'])).map((c) {
                            return DropdownMenuItem<String>(
                              value: c['id'],
                              child: Text(c['name'] ?? 'Unknown Class'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              controller.lockSettingsByClass[value] = LockSettings(isLocked: false);
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    ElevatedButton(
                      onPressed: controller.isLoading.value
                          ? null
                          : () => controller.saveData(context).then((_) {
                              AppRoutes.goBack(context: context, backRoute: '/curriculum/${widget.studyProgramId}');
                            }),
                      child: Text(
                        AppHelper.translate(widget.activityId == null ? 'add_activity' : 'update_activity').toTitleCase(),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
