import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:file_picker/file_picker.dart';

import '../controllers/learning_unit_form_controller.dart';

class LearningUnitFormScreen extends StatelessWidget {
  final String studyProgramId;
  final String? learningUnitId;

  const LearningUnitFormScreen({super.key, required this.studyProgramId, this.learningUnitId});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(LearningUnitFormController(studyProgramId: studyProgramId, learningUnitId: learningUnitId));

    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(learningUnitId == null ? 'add_learning_unit' : 'edit_learning_unit').toTitleCase(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        body: controller.isLoading.value
            ? LoadingAnimationWidget()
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
                          items: controller.modules.map((module) {
                            return DropdownMenuItem<String>(
                              value: module['id'],
                              child: Text(module['title'] ?? 'Unknown Module'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            controller.selectedModuleId.value = value ?? '';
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
                        hintText: AppHelper.translate('enter_learning_unit_title').toTitleCase(),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    TextField(
                      controller: controller.lessonPlanUrlController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('lesson_plan_url').toTitleCase(),
                        hintText: AppHelper.translate('enter_lesson_plan_url').toTitleCase(),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.upload_file),
                      onPressed: () async {
                        final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx']);
                        if (file != null) {
                          controller.lessonPlanFile.value = file;
                          controller.lessonPlanUrlController.text = file.name;
                        }
                      },
                    ),
                    const SizedBox(height: kSpacing),
                    TextField(
                      controller: controller.lessonPlanContentController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('lesson_plan_content').toTitleCase(),
                        hintText: AppHelper.translate('enter_lesson_plan_content').toTitleCase(),
                      ),
                      maxLines: 5,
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
                          AppHelper.translate('assigned_classes').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 40,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: controller.classes.map((c) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    showCheckmark: false,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(kBorderRadius),
                                      side: BorderSide(
                                        color: controller.selectedClassIds.contains(c['id']) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                      ),
                                    ),
                                    label: Text(
                                      c['name'] ?? 'Unknown Class',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: controller.selectedClassIds.contains(c['id']) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                      ),
                                    ),
                                    selected: controller.selectedClassIds.contains(c['id']),
                                    onSelected: (selected) {
                                      if (selected) {
                                        controller.selectedClassIds.add(c['id']);
                                      } else {
                                        controller.selectedClassIds.remove(c['id']);
                                      }
                                    },
                                    selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                                    backgroundColor: Theme.of(context).cardColor,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    ElevatedButton(
                      onPressed: controller.isLoading.value
                          ? null
                          : () => controller.saveData(context).then((_) {
                              AppRoutes.goBack(context: context);
                            }),
                      child: Text(
                        AppHelper.translate(learningUnitId == null ? 'add_learning_unit' : 'update_learning_unit').toTitleCase(),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
