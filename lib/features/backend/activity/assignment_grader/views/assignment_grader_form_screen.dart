import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/assignment_grader_form_controller.dart';

class AssignmentGraderFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const AssignmentGraderFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<AssignmentGraderFormScreen> createState() => _AssignmentGraderFormScreenState();
}

class _AssignmentGraderFormScreenState extends State<AssignmentGraderFormScreen> {
  late AssignmentGraderFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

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
      controller.selectedClassIds.clear();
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

  Widget _buildClassSubFormField() => Column(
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
      Obx(
        () => SizedBox(
          height: 40,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: controller.classLoading.value
                ? _buildShimmerPlaceholder(context)
                : controller.classes.isEmpty
                ? Text(
                    AppHelper.translate('no_classes_associated').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                  )
                : Row(
                    children: controller.classes.map((c) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(kBorderRadius),
                            side: BorderSide(
                              color: controller.selectedClassIds.contains(c.id) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            ),
                          ),
                          label: Text(
                            c.name ?? 'Unknown Class',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: controller.selectedClassIds.contains(c.id) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          selected: controller.selectedClassIds.contains(c.id),
                          onSelected: (selected) {
                            if (selected) {
                              controller.selectedClassIds.add(c.id ?? '');
                              controller.setClassSchedule(c.id ?? '', startTime: Timestamp.now(), endTime: Timestamp.now());
                            } else {
                              controller.selectedClassIds.remove(c.id);
                              controller.classSchedules.remove(c.id);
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
      ),
    ],
  );

  Widget _buildShimmerPlaceholder(BuildContext context) => Shimmer.fromColors(
    baseColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
    highlightColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
    child: Row(
      children: List.generate(
        3,
        (index) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Container(
            width: 100,
            height: 32,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildAssignmentDetailsField() => FormBuilderTextField(
    name: 'assignment_details',
    controller: controller.assignmentDetailsController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('assignment_details').toTitleCase()}*',
      hintText: AppHelper.translate('enter_assignment_details').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 5,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildGradingInstructionsField() => FormBuilderTextField(
    name: 'grading_instructions',
    controller: controller.gradingInstructionsController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('grading_instructions').toTitleCase()}*',
      hintText: AppHelper.translate('enter_grading_instructions').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildBriefDescriptionField() => FormBuilderTextField(
    name: 'brief_description',
    controller: controller.briefDescriptionController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('brief_description').toTitleCase(),
      hintText: AppHelper.translate('enter_brief_description').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
  );

  Widget _buildRubricItemsField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${AppHelper.translate('rubric_items').toTitleCase()}*',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          DynamicButton(
            onTap: controller.addRubricItem,
            builder: (isHovered) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.add_line, color: Colors.white, size: 16),
                  SizedBox(width: 5),
                  Text(
                    AppHelper.translate('add_rubric_item').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            borderRadius: BorderRadius.circular(5),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Obx(
        () => ListView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          itemCount: controller.rubricItems.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${AppHelper.translate('rubric_item').toTitleCase()} ${index + 1}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Remix.delete_bin_line, color: Theme.of(context).colorScheme.error),
                        onPressed: () => controller.removeRubricItem(index),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FormBuilderTextField(
                          name: 'rubric_content_$index',
                          controller: controller.rubricContentControllers[index],
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: '${AppHelper.translate('content').toTitleCase()}*',
                            hintText: AppHelper.translate('enter_rubric_content').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          onChanged: (value) => controller.updateRubricItem(index, content: value),
                        ),
                      ),
                      SizedBox(width: kSpacing),
                      Expanded(
                        child: FormBuilderTextField(
                          name: 'rubric_description_$index',
                          controller: controller.rubricDescriptionControllers[index],
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: '${AppHelper.translate('description').toTitleCase()}*',
                            hintText: AppHelper.translate('enter_rubric_description').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          onChanged: (value) => controller.updateRubricItem(index, description: value),
                        ),
                      ),
                      SizedBox(width: kSpacing),
                      SizedBox(
                        width: 120,
                        child: FormBuilderTextField(
                          name: 'rubric_score_$index',
                          controller: controller.rubricScoreControllers[index],
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: '${AppHelper.translate('score').toTitleCase()}*',
                            hintText: AppHelper.translate('enter_score').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          keyboardType: TextInputType.number,
                          validator: FormBuilderValidators.compose([
                            FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                            FormBuilderValidators.numeric(errorText: AppHelper.translate('numeric_required')),
                          ]),
                          onChanged: (value) => controller.updateRubricItem(index, score: value),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildLanguageField() => DropdownButtonFormField<String>(
    value: controller.outputLanguage.value,
    style: AppDecoration.inputTextStyle(context),
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('output_language').toTitleCase()}*',
      hintText: AppHelper.translate('select_language').toSentenceCase(),
    ),
    items: controller.languages.map((lang) {
      return DropdownMenuItem<String>(
        value: lang['code'],
        child: Text(lang['name']!),
      );
    }).toList(),
    onChanged: (value) => controller.outputLanguage.value = value!,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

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
              hintText: 'e.g., Creative Writing Assignment on "A Day in 2050"',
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

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: Text(
                AppHelper.translate(widget.activity == null ? 'add_assignment_grader' : 'edit_assignment_grader').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            body: controller.firstLoading.value
                ? LoadingAnimationWidget()
                : SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      vertical: kSpacing,
                      horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                    ),
                    child: Column(
                      children: [
                        _buildAiGenerationSection(),
                        Container(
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
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildBriefDescriptionField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildAssignmentDetailsField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildGradingInstructionsField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildRubricItemsField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildLanguageField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildClassSubFormField()),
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
                      ],
                    ),
                  ),
          ),
          if (controller.isGeneratingAi.value) LoadingAnimationWidget(),
        ],
      ),
    );
  }
}
