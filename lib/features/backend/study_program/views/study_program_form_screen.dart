import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/study_program/controllers/study_program_form_controller.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class StudyProgramFormScreen extends StatelessWidget {
  final String? studyProgramId;

  const StudyProgramFormScreen({super.key, this.studyProgramId});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(StudyProgramFormController(spId: studyProgramId), tag: 'form_$studyProgramId');
    return Obx(
      () => Scaffold(
        backgroundColor: Colors.transparent,
        // appBar: AppBar(
        //   title: Text(
        //     AppHelper.translate(studyProgramId == null ? 'add_study_program' : 'edit_study_program').toTitleCase(),
        //     style: Theme.of(context).textTheme.titleMedium,
        //   ),
        //   actions: studyProgramId != null
        //       ? [
        //           IconButton(
        //             icon: const Icon(Icons.book),
        //             onPressed: () => context.go('/curriculum/$studyProgramId'),
        //             tooltip: AppHelper.translate('manage_curriculum').toTitleCase(),
        //           ),
        //         ]
        //       : null,
        // ),
        body: controller.firstLoading.value || !controller.firestoreRefs.isInitialized.value
            ? LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller.titleController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('title').toTitleCase(),
                        hintText: AppHelper.translate('enter_study_program_title').toTitleCase(),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                    ),
                    const SizedBox(height: kSpacing * 2),
                    TextField(
                      controller: controller.academicYearController,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('academic_year').toTitleCase(),
                        hintText: AppHelper.translate('enter_academic_year').toTitleCase(),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                    ),
                    const SizedBox(height: kSpacing * 2),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controller.syllabusUrlController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: AppHelper.translate('syllabus_url').toTitleCase(),
                              hintText: AppHelper.translate('enter_syllabus_url').toTitleCase(),
                            ),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.upload_file),
                          onPressed: () async {
                            final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx']);
                            if (file != null) {
                              controller.syllabusFile.value = file;
                              controller.syllabusUrlController.text = file.name;
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('subject').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 40,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: controller.subjects.map((subject) {
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      showCheckmark: false,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(kBorderRadius),
                                        side: BorderSide(
                                          color: controller.selectedSubjectId.value == subject['id'] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                        ),
                                      ),
                                      label: Text(
                                        subject['title'] ?? 'Unknown Subject',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: controller.selectedSubjectId.value == subject['id'] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                        ),
                                      ),
                                      selected: controller.selectedSubjectId.value == subject['id'],
                                      onSelected: (selected) {
                                        if (selected) {
                                          controller.selectedSubjectId.value = subject['id'];
                                        } else {
                                          controller.selectedSubjectId.value = '';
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
                    ),
                    const SizedBox(height: kSpacing),
                    Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('assigned_classes').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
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
                    ),
                    const SizedBox(height: kSpacing),
                    // Dynamic TextFields for Objectives
                    Text(
                      AppHelper.translate('objectives').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: kSpacing),
                    Obx(
                      () => Column(
                        children: [
                          for (int i = 0; i < controller.objectives.length; i++) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: TextEditingController(text: controller.objectives[i]),
                                    onChanged: (value) => controller.objectives[i] = value,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      labelText: '${AppHelper.translate('objective')} ${i + 1}',
                                      hintText: AppHelper.translate('enter_learning_objective').toTitleCase() ?? 'Enter learning objective...',
                                    ),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => controller.removeObjective(i),
                                  tooltip: AppHelper.translate('remove').toTitleCase(),
                                ),
                              ],
                            ),
                            const SizedBox(height: kSpacing),
                          ],
                          if (controller.objectives.isEmpty)
                            Text(
                              AppHelper.translate('no_objectives_added').toTitleCase() ?? 'No objectives added yet.',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: controller.isLoading.value ? null : controller.addObjective,
                              icon: const Icon(Icons.add),
                              label: Text(AppHelper.translate('add_objective').toTitleCase() ?? 'Add Objective'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    ElevatedButton(
                      onPressed: controller.isLoading.value ? null : () => controller.saveData(context),
                      child: Text(AppHelper.translate(studyProgramId == null ? 'add_study_program' : 'update_study_program').toTitleCase()),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
