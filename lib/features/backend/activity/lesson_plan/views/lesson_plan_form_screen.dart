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
import '../controllers/lesson_plan_form_controller.dart';

class LessonPlanFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const LessonPlanFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<LessonPlanFormScreen> createState() => _LessonPlanFormScreenState();
}

class _LessonPlanFormScreenState extends State<LessonPlanFormScreen> {
  late LessonPlanFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      LessonPlanFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<LessonPlanFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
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

  Widget _buildOverviewField() => FormBuilderTextField(
    name: 'overview',
    controller: controller.overviewController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('overview').toTitleCase()}*',
      hintText: AppHelper.translate('enter_lesson_overview').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildObjectivesField() => FormBuilderTextField(
    name: 'objectives',
    controller: controller.objectivesController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('objectives').toTitleCase()}*',
      hintText: AppHelper.translate('enter_lesson_objectives').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildMaterialsField() => FormBuilderTextField(
    name: 'materials',
    controller: controller.materialsController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('materials').toTitleCase()}*',
      hintText: AppHelper.translate('enter_required_materials').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildProcedureField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${AppHelper.translate('procedure').toTitleCase()}*',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          DynamicButton(
            onTap: controller.addProcedureStep,
            builder: (isHovered) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.add_line, color: Colors.white, size: 16),
                  SizedBox(width: 5),
                  Text(
                    AppHelper.translate('add_step').toTitleCase(),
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
          itemCount: controller.procedureSteps.length,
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
                        '${AppHelper.translate('step').toTitleCase()} ${index + 1}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Remix.delete_bin_line, color: Theme.of(context).colorScheme.error),
                        onPressed: () => controller.removeProcedureStep(index),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FormBuilderTextField(
                          name: 'procedure_title_$index',
                          controller: controller.procedureTitleControllers[index],
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: '${AppHelper.translate('step_title').toTitleCase()}*',
                            hintText: AppHelper.translate('enter_step_title').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          onChanged: (value) => controller.updateProcedureStep(index, title: value),
                        ),
                      ),
                      SizedBox(width: kSpacing),
                      SizedBox(
                        width: 120,
                        child: FormBuilderTextField(
                          name: 'procedure_duration_$index',
                          controller: controller.procedureDurationControllers[index],
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('duration').toTitleCase(),
                            hintText: AppHelper.translate('ex. 30 min').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          onChanged: (value) => controller.updateProcedureStep(index, duration: value),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FormBuilderTextField(
                    name: 'procedure_description_$index',
                    controller: controller.procedureDescriptionControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('description').toTitleCase()}*',
                      hintText: AppHelper.translate('enter_step_description').toSentenceCase(),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    maxLines: 4,
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    onChanged: (value) => controller.updateProcedureStep(index, description: value),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildAssessmentField() => FormBuilderTextField(
    name: 'assessment',
    controller: controller.assessmentController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('assessment').toTitleCase()}*',
      hintText: AppHelper.translate('enter_assessment_methods').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildHomeworkField() => FormBuilderTextField(
    name: 'homework',
    controller: controller.homeworkController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('homework').toTitleCase(),
      hintText: AppHelper.translate('enter_homework_assignment').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activity == null ? 'add_lesson_plan' : 'edit_lesson_plan').toTitleCase(),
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
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildOverviewField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildObjectivesField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildMaterialsField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildProcedureField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildAssessmentField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildHomeworkField()),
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
              ),
      ),
    );
  }
}
