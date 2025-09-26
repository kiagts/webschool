import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/quiz_form_controller.dart';
import 'class_quiz_config_screen.dart';

class QuizFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const QuizFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<QuizFormScreen> createState() => _QuizFormScreenState();
}

class _QuizFormScreenState extends State<QuizFormScreen> {
  late QuizFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      QuizFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<QuizFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Future<void> showClassSelectionDialog(BuildContext context) async {
    final selectedClass = Rxn<ClassroomModel>();

    await AppModal.show(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AppHelper.translate('quiz_assignment').toTitleCase(),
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
                    builder: (context) => ClassQuizConfigScreen(
                      onSave: (classId, {startTime, endTime}) {
                        controller.setClassSchedule(
                          classId,
                          startTime: startTime,
                          endTime: endTime,
                        );
                      },
                      classroom: selectedClass.value!,
                      initialStartTime: controller.classSchedules[selectedClass.value!.id!]?['startTime']?.toDate(),
                      initialEndTime: controller.classSchedules[selectedClass.value!.id!]?['endTime']?.toDate(),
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

  Future<void> navigateToQuestionManagement() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuizQuestionManagementScreen(
          questions: controller.quizQuestions,
          onSave: (updatedQuestions) {
            controller.updateQuizQuestions(updatedQuestions);
          },
        ),
      ),
    );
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
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppHelper.translate('class_assignment').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          DynamicButton(
            onTap: () => showClassSelectionDialog(context),
            builder: (isHovered) => Text(
              AppHelper.translate('add_class').toSentenceCase(),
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
                                Remix.edit_line,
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
                                    builder: (context) => ClassQuizConfigScreen(
                                      onSave: (classId, {startTime, endTime}) {
                                        controller.setClassSchedule(
                                          classId,
                                          startTime: startTime,
                                          endTime: endTime,
                                        );
                                      },
                                      classroom: selectedClass,
                                      initialStartTime: (entry.value['startTime'] as Timestamp?)?.toDate(),
                                      initialEndTime: (entry.value['endTime'] as Timestamp?)?.toDate(),
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                Remix.delete_bin_line,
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
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _buildQuestionInfoField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Obx(
            () => Text(
              '${AppHelper.translate('questions_added').toTitleCase()}: ${controller.quizQuestions.length}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          DynamicButton(
            onTap: navigateToQuestionManagement,
            builder: (isHovered) => Text(
              AppHelper.translate('manage_questions').toSentenceCase(),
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
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activity == null ? 'add_quiz' : 'edit_quiz').toTitleCase(),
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

                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: FormBuilderTextField(
                        name: 'instruction',
                        controller: controller.instructionController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('instruction').toTitleCase(),
                          hintText: AppHelper.translate('enter_instruction').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        maxLines: 3,
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'number_of_questions',
                        controller: controller.numberOfQuestionsController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: '${AppHelper.translate('number_of_questions').toTitleCase()}*',
                          hintText: AppHelper.translate('enter_number_of_questions').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        keyboardType: TextInputType.number,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          FormBuilderValidators.numeric(),
                          FormBuilderValidators.min(1, errorText: AppHelper.translate('must_be_positive')),
                        ]),
                      ),
                    ),

                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'duration',
                        controller: controller.durationController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('duration_minutes').toTitleCase(),
                          hintText: AppHelper.translate('enter_duration').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        keyboardType: TextInputType.number,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.numeric(),
                          FormBuilderValidators.min(1, errorText: AppHelper.translate('must_be_positive')),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'number_of_attempts',
                        controller: controller.numberOfAttemptsController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('number_of_attempts').toTitleCase(),
                          hintText: AppHelper.translate('enter_number_of_attempts').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        keyboardType: TextInputType.number,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.numeric(),
                          FormBuilderValidators.min(1, errorText: AppHelper.translate('must_be_positive')),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'passing_grade',
                        controller: controller.passingGradeController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('passing_grade').toTitleCase(),
                          hintText: AppHelper.translate('enter_passing_grade').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        keyboardType: TextInputType.number,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.numeric(),
                          FormBuilderValidators.min(0, errorText: AppHelper.translate('must_be_non_negative')),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildQuestionInfoField()),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Row(
                        children: [
                          Obx(
                            () => Checkbox(
                              value: controller.randomQuestion.value,
                              onChanged: (value) {
                                controller.randomQuestion.value = value ?? false;
                              },
                            ),
                          ),
                          Text(
                            AppHelper.translate('randomize_questions').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Row(
                        children: [
                          Obx(
                            () => Checkbox(
                              value: controller.suspiciousProtection.value,
                              onChanged: (value) {
                                controller.suspiciousProtection.value = value ?? false;
                              },
                            ),
                          ),
                          Text(
                            AppHelper.translate('enable_suspicious_protection').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    if (controller.suspiciousProtection.value)
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: FormBuilderTextField(
                          name: 'suspicious_tolerance',
                          controller: controller.suspiciousToleranceController,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('suspicious_tolerance').toTitleCase(),
                            hintText: AppHelper.translate('enter_suspicious_tolerance').toSentenceCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                          keyboardType: TextInputType.number,
                          validator: FormBuilderValidators.compose([
                            FormBuilderValidators.numeric(),
                            FormBuilderValidators.min(0, errorText: AppHelper.translate('must_be_non_negative')),
                          ]),
                        ),
                      ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Row(
                        children: [
                          Obx(
                            () => Checkbox(
                              value: controller.questionTimer.value,
                              onChanged: (value) {
                                controller.questionTimer.value = value ?? false;
                              },
                            ),
                          ),
                          Text(
                            AppHelper.translate('enable_question_timer').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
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

class QuizQuestionManagementScreen extends StatelessWidget {
  final List<Map<String, dynamic>> questions;
  final void Function(List<Map<String, dynamic>> updatedQuestions) onSave;

  const QuizQuestionManagementScreen({
    super.key,
    required this.questions,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('manage_questions').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: Text(AppHelper.translate('question_management_placeholder').toSentenceCase()),
      ),
    );
  }
}
