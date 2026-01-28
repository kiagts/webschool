import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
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
    );
  }

  @override
  void dispose() {
    Get.delete<LessonPlanFormController>();
    super.dispose();
  }

  // --- Helper for Standard TextFormField ---
  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    String? hintText,
    int maxLines = 1,
    bool isRequired = false,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: isRequired ? '$labelText*' : labelText,
        hintText: hintText,
      ),
      style: AppDecoration.inputTextStyle(context),
      onChanged: onChanged,
      validator: isRequired
          ? (value) {
              if (value == null || value.trim().isEmpty) {
                return AppHelper.translate('required');
              }
              return null;
            }
          : null,
    );
  }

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
              hintText: 'e.g., Photosynthesis for Grade 5 biology',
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
                        child: _buildTextField(
                          controller: controller.procedureTitleControllers[index],
                          labelText: AppHelper.translate('step_title').toTitleCase(),
                          hintText: AppHelper.translate('enter_step_title').toSentenceCase(),
                          isRequired: true,
                          onChanged: (value) => controller.updateProcedureStep(index, title: value),
                        ),
                      ),
                      SizedBox(width: kSpacing),
                      SizedBox(
                        width: 120,
                        child: _buildTextField(
                          controller: controller.procedureDurationControllers[index],
                          labelText: AppHelper.translate('duration').toTitleCase(),
                          hintText: AppHelper.translate('ex. 30 min').toSentenceCase(),
                          onChanged: (value) => controller.updateProcedureStep(index, duration: value),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: controller.procedureDescriptionControllers[index],
                    labelText: AppHelper.translate('description').toTitleCase(),
                    hintText: AppHelper.translate('enter_step_description').toSentenceCase(),
                    maxLines: 4,
                    isRequired: true,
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
        body: Stack(
          children: [
            // 1. MAIN CONTENT
            controller.firstLoading.value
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
                        child: Form(
                          key: controller.formKey,
                          child: StaggeredGrid.count(
                            crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                            crossAxisSpacing: kSpacing,
                            mainAxisSpacing: kSpacing * 2,
                            children: [
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildAiGenerationSection(),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.titleController,
                                  labelText: AppHelper.translate('title').toTitleCase(),
                                  hintText: AppHelper.translate('title').toTitleCase(),
                                  isRequired: true,
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.overviewController,
                                  labelText: AppHelper.translate('overview').toTitleCase(),
                                  hintText: AppHelper.translate('enter_lesson_overview').toSentenceCase(),
                                  maxLines: 3,
                                  isRequired: true,
                                ),
                              ),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.objectivesController,
                                  labelText: AppHelper.translate('objectives').toTitleCase(),
                                  hintText: AppHelper.translate('enter_lesson_objectives').toSentenceCase(),
                                  maxLines: 3,
                                  isRequired: true,
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.materialsController,
                                  labelText: AppHelper.translate('materials').toTitleCase(),
                                  hintText: AppHelper.translate('enter_required_materials').toSentenceCase(),
                                  maxLines: 3,
                                  isRequired: true,
                                ),
                              ),
                              StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildProcedureField()),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.assessmentController,
                                  labelText: AppHelper.translate('assessment').toTitleCase(),
                                  hintText: AppHelper.translate('enter_assessment_methods').toSentenceCase(),
                                  maxLines: 3,
                                  isRequired: true,
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: _buildTextField(
                                  controller: controller.homeworkController,
                                  labelText: AppHelper.translate('homework').toTitleCase(),
                                  hintText: AppHelper.translate('enter_homework_assignment').toSentenceCase(),
                                  maxLines: 3,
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

            // 2. AI THINKING OVERLAY
            if (controller.isGeneratingAi.value) const _AiThinkingOverlay(),
          ],
        ),
      ),
    );
  }
}

class _AiThinkingOverlay extends StatefulWidget {
  const _AiThinkingOverlay();

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;

  final List<String> _thinkingMessages = ["Analyzing topic...", "Structuring lesson plan...", "Drafting objectives...", "Designing procedures...", "Finalizing content..."];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() {
          _textIndex = (_textIndex + 1) % _thinkingMessages.length;
        });
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String currentMsg = _thinkingMessages[_textIndex];
    if (Get.find<LessonPlanFormController>().selectedAiLanguage.value == 'Indonesian') {
      final indoMessages = ["Menganalisis topik...", "Menyusun rencana pelajaran...", "Merancang tujuan pembelajaran...", "Membuat prosedur langkah demi langkah...", "Menyelesaikan konten..."];
      currentMsg = indoMessages[_textIndex];
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.4),
      child: Center(
        child: Container(
          height: 250,
          width: 250,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Remix.openai_fill,
                    size: 48,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(opacity: animation, child: child);
                },
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.titleMedium?.color,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 150,
                child: LinearProgressIndicator(
                  backgroundColor: Theme.of(context).dividerColor,
                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
