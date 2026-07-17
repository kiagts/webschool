import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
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
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // --- AI Overlay Status Tracker ---
  late Worker _aiWorker;
  bool _isDialogShowing = false;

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

    // Memicu Full Screen Dialog untuk Overlay AI
    _aiWorker = ever(controller.isGeneratingAi, (bool isGenerating) {
      if (isGenerating) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          barrierDismissible: false,
          useRootNavigator: true, // Membuatnya Full Screen
          useSafeArea: false, // Menutupi seluruh tepi area
          barrierColor: Colors.transparent,
          builder: (context) => WillPopScope(
            onWillPop: () async => false, // Mencegah back saat memuat
            child: Material(
              type: MaterialType.transparency,
              child: _AiThinkingOverlay(language: controller.selectedAiLanguage.value),
            ),
          ),
        ).then((_) {
          _isDialogShowing = false;
        });
      } else {
        if (_isDialogShowing && mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          _isDialogShowing = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _aiWorker.dispose();
    Get.delete<AssignmentGraderFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Widget _futuristicFormBuilderField(
    String name,
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? hint,
    required Color textSub,
    required Color inputBg,
    void Function(String?)? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
            onChanged: onChanged,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} ${title.toLowerCase()}...',
              borderRadius: 8,
              bgColor: inputBg,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Remix.draft_line, color: Colors.orange, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('assignment_details'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(AppHelper.translate('enter_assignment_details'), style: TextStyle(fontSize: 12, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          _buildAiGenerationSection(isDark, primaryColor, cardBg, textMain, textSub, borderColor, inputBg),
          const SizedBox(height: 24),

          _futuristicFormBuilderField(
            'title',
            AppHelper.translate('title'),
            controller.titleController,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 16),
          _futuristicFormBuilderField('brief_description', AppHelper.translate('brief_description'), controller.briefDescriptionController, maxLines: 3, textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 16),

          isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('module')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<Module>(
                              labelText: '',
                              hintText: AppHelper.translate('select_module'),
                              selectedValue: controller.selectedModule.value,
                              asyncItems: (filter) async => controller.modules,
                              itemAsString: (item) => item.title ?? 'Unknown Module',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedModule.value = item;
                                await controller.loadLearningUnits();
                                controller.selectedLearningUnit.value = null;
                                controller.classes.clear();
                                controller.selectedClassIds.clear();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('learning_unit')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<LearningUnit>(
                              labelText: '',
                              hintText: AppHelper.translate('select_learning_unit'),
                              selectedValue: controller.selectedLearningUnit.value,
                              asyncItems: (filter) async => controller.learningUnits,
                              itemAsString: (item) => item.title ?? 'Unknown Unit',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedLearningUnit.value = item;
                                await controller.loadClasses();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('module')}*",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                        ),
                        const SizedBox(height: 6),
                        Obx(
                          () => DropdownSearchFieldWidget<Module>(
                            labelText: '',
                            hintText: AppHelper.translate('select_module'),
                            selectedValue: controller.selectedModule.value,
                            asyncItems: (filter) async => controller.modules,
                            itemAsString: (item) => item.title ?? 'Unknown Module',
                            dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                            onChanged: (item) async {
                              controller.selectedModule.value = item;
                              await controller.loadLearningUnits();
                              controller.selectedLearningUnit.value = null;
                              controller.classes.clear();
                              controller.selectedClassIds.clear();
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('learning_unit')}*",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                        ),
                        const SizedBox(height: 6),
                        Obx(
                          () => DropdownSearchFieldWidget<LearningUnit>(
                            labelText: '',
                            hintText: AppHelper.translate('select_learning_unit'),
                            selectedValue: controller.selectedLearningUnit.value,
                            asyncItems: (filter) async => controller.learningUnits,
                            itemAsString: (item) => item.title ?? 'Unknown Unit',
                            dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                            onChanged: (item) async {
                              controller.selectedLearningUnit.value = item;
                              await controller.loadClasses();
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 16),

          _futuristicFormBuilderField(
            'assignment_details',
            AppHelper.translate('assignment_details'),
            controller.assignmentDetailsController,
            maxLines: 5,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 16),
          _futuristicFormBuilderField(
            'grading_instructions',
            AppHelper.translate('grading_instructions'),
            controller.gradingInstructionsController,
            maxLines: 3,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 24),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${AppHelper.translate('output_language')}*",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
              ),
              const SizedBox(height: 6),
              Container(
                height: 45,
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: DropdownButtonFormField<String>(
                  value: controller.outputLanguage.value,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: const InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero, isDense: true),
                  items: controller.languages.map((lang) => DropdownMenuItem<String>(value: lang['code'], child: Text(lang['name']!))).toList(),
                  onChanged: (value) => controller.outputLanguage.value = value!,
                  validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          Divider(color: borderColor, height: 1),
          const SizedBox(height: 24),
          _buildRubricItemsField(primaryColor, textSub, inputBg, borderColor),
          const SizedBox(height: 32),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 24),

          Text(
            AppHelper.translate('assigned_classes').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          Obx(
            () => controller.classLoading.value
                ? _buildShimmerPlaceholder(isDark)
                : controller.classes.isEmpty
                ? Text(AppHelper.translate('no_classes_associated'), style: TextStyle(color: textSub, fontSize: 12))
                : Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: controller.classes.map((c) {
                      final isSelected = controller.selectedClassIds.contains(c.id);
                      return InkWell(
                        onTap: () {
                          if (isSelected) {
                            controller.selectedClassIds.remove(c.id);
                            controller.classSchedules.remove(c.id);
                          } else {
                            controller.selectedClassIds.add(c.id ?? '');
                            controller.setClassSchedule(c.id ?? '', startTime: Timestamp.now(), endTime: Timestamp.now());
                          }
                        },
                        borderRadius: BorderRadius.circular(30),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor : (isDark ? inputBg : Colors.white),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: isSelected ? primaryColor : borderColor, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isSelected ? Remix.check_line : Remix.add_line, color: isSelected ? Colors.white : textSub, size: 14),
                              const SizedBox(width: 6),
                              Text(
                                c.name ?? '',
                                style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : textSub),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 40),

          SizedBox(
            width: double.infinity,
            height: 45,
            child: Obx(
              () => DynamicButton(
                onTap: () {
                  if (_formKey.currentState!.validate()) controller.saveData(context);
                },
                backgroundColor: primaryColor,
                borderRadius: BorderRadius.circular(8),
                isLoading: controller.isLoading.value,
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate(widget.activity == null ? 'add_assignment_grader' : 'update_assignment_grader').toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          AppHelper.translate(widget.activity == null ? 'add_assignment_grader' : 'edit_assignment_grader').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: FormBuilder(key: _formKey, child: bodyContent()),
                  ),
                  Obx(() {
                    if (controller.firstLoading.value) {
                      return Container(
                        color: cardBg,
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiGenerationSection(bool isDark, Color primaryColor, Color cardBg, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? inputBg : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.magic_line, color: primaryColor, size: 18),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('generate_with_ai').toTitleCase(),
                style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(context, hintText: 'e.g., Creative Writing Assignment on "A Day in 2050"', bgColor: isDark ? cardBg : Colors.white),
            style: AppDecoration.inputTextStyle(context),
            maxLines: 2,
          ),
          const SizedBox(height: 12),

          // --- UI Upload PDF ---
          Obx(
            () => Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: controller.aiPdfFileName.value != null ? primaryColor.withOpacity(0.1) : (isDark ? cardBg : Colors.white),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: controller.aiPdfFileName.value != null ? primaryColor : borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.file_pdf_line, size: 16, color: controller.aiPdfFileName.value != null ? primaryColor : textSub),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            controller.aiPdfFileName.value ?? 'Attach PDF as reference (Optional)',
                            style: TextStyle(fontSize: 12, color: controller.aiPdfFileName.value != null ? primaryColor : textSub),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (controller.aiPdfFileName.value != null)
                          InkWell(
                            onTap: () {
                              controller.aiPdfFileName.value = null;
                              controller.aiPdfContextText.value = '';
                            },
                            child: const Icon(Remix.close_circle_line, size: 16, color: Colors.redAccent),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DynamicButton(
                  onTap: () => controller.pickAndExtractPdfForAi(),
                  isLoading: controller.isExtractingPdf.value,
                  backgroundColor: isDark ? cardBg : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  builder: (_) => Icon(Remix.upload_cloud_line, color: textMain, size: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? cardBg : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Obx(
                  () => DropdownButton<String>(
                    value: controller.selectedAiLanguage.value,
                    underline: const SizedBox(),
                    icon: Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
                    dropdownColor: cardBg,
                    items: ['English', 'Indonesian']
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(lang, style: TextStyle(fontSize: 12, color: textMain)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) controller.setAiLanguage(val);
                    },
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: DynamicButton(
                  onTap: () => controller.generateAiContent(),
                  backgroundColor: primaryColor,
                  borderRadius: BorderRadius.circular(8),
                  builder: (isHovered) => Row(
                    children: [
                      const Icon(Remix.sparkling_line, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('generate'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRubricItemsField(Color primaryColor, Color textSub, Color inputBg, Color borderColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${AppHelper.translate('rubric_items').toTitleCase()}*',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
            ),
            DynamicButton(
              onTap: controller.addRubricItem,
              backgroundColor: Theme.of(context).brightness == Brightness.dark ? inputBg : Colors.white,
              borderRadius: BorderRadius.circular(30),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.add_line, color: textSub, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('add_rubric_item').toTitleCase(),
                    style: TextStyle(color: textSub, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Obx(
          () => ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.rubricItems.length,
            itemBuilder: (context, index) => Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${AppHelper.translate('rubric_item').toUpperCase()} ${index + 1}',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor, letterSpacing: 1.0),
                      ),
                      InkWell(
                        onTap: () => controller.removeRubricItem(index),
                        child: const Icon(Remix.delete_bin_6_line, color: Colors.redAccent, size: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _futuristicFormBuilderField(
                          'rubric_content_$index',
                          AppHelper.translate('content'),
                          controller.rubricContentControllers[index],
                          hint: AppHelper.translate('enter_rubric_content').toSentenceCase(),
                          textSub: textSub,
                          inputBg: Theme.of(context).cardColor,
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          onChanged: (value) => controller.updateRubricItem(index, content: value),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 100,
                        child: _futuristicFormBuilderField(
                          'rubric_score_$index',
                          AppHelper.translate('score'),
                          controller.rubricScoreControllers[index],
                          hint: 'e.g. 10',
                          textSub: textSub,
                          inputBg: Theme.of(context).cardColor,
                          type: TextInputType.number,
                          validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric()]),
                          onChanged: (value) => controller.updateRubricItem(index, score: value),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _futuristicFormBuilderField(
                    'rubric_description_$index',
                    AppHelper.translate('description'),
                    controller.rubricDescriptionControllers[index],
                    maxLines: 2,
                    hint: AppHelper.translate('enter_rubric_description').toSentenceCase(),
                    textSub: textSub,
                    inputBg: Theme.of(context).cardColor,
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    onChanged: (value) => controller.updateRubricItem(index, description: value),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerPlaceholder(bool isDark) => Shimmer.fromColors(
    baseColor: isDark ? const Color(0xFF262837) : Colors.grey.shade100,
    highlightColor: isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(
        3,
        (index) => Container(
          width: 100,
          height: 36,
          decoration: BoxDecoration(color: isDark ? const Color(0xFF262837) : Colors.white, borderRadius: BorderRadius.circular(30)),
        ),
      ),
    ),
  );
}

class _AiThinkingOverlay extends StatefulWidget {
  final String language;

  const _AiThinkingOverlay({super.key, required this.language});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;
  final List<String> _thinkingMessages = ["Analyzing requirements...", "Formulating assignment details...", "Drafting grading instructions...", "Designing rubric criteria...", "Finalizing configuration..."];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(CurvedAnimation(parent: _animController, curve: Curves.easeInOut));
    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _textIndex = (_textIndex + 1) % _thinkingMessages.length);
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
    if (widget.language == 'Indonesian') {
      currentMsg = ["Menganalisis persyaratan...", "Merumuskan detail tugas...", "Menyusun instruksi penilaian...", "Merancang kriteria rubrik...", "Menyelesaikan konfigurasi..."][_textIndex];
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
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, spreadRadius: 5)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.openai_fill, size: 48, color: Theme.of(context).primaryColor),
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
