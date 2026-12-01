import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_question_management_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          AppHelper.translate('quiz_assignment').toTitleCase(),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Obx(
                  () => DropdownSearchFieldWidget<ClassroomModel>(
                    labelText: AppHelper.translate('select_class').toTitleCase(),
                    hintText: AppHelper.translate('select_class').toSentenceCase(),
                    selectedValue: selectedClass.value,
                    asyncItems: (filter) async {
                      final moduleClassIds = controller.selectedModule.value?.assignedClassIds ?? [];
                      final unitClassIds = controller.selectedLearningUnit.value?.assignedClassIds ?? [];
                      final programClassIds = controller.studyProgram.value?.assignedClassIds ?? [];

                      return controller.classes.where((c) {
                        final id = c.id ?? '';
                        if (id.isEmpty) return false;
                        final isAvailableInHierarchy = moduleClassIds.contains(id) && unitClassIds.contains(id) && programClassIds.contains(id);
                        return isAvailableInHierarchy && !controller.classSchedules.containsKey(id);
                      }).toList();
                    },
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
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel').toTitleCase(),
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
          ),
          DynamicButton(
            onTap: () async {
              final chosenClass = selectedClass.value;
              if (chosenClass != null) {
                Navigator.pop(ctx);
                await Future.delayed(const Duration(milliseconds: 150));
                if (!context.mounted) return;

                final existingSchedule = controller.classSchedules[chosenClass.id ?? ''];
                final rawStart = existingSchedule?['startTime'];
                final rawEnd = existingSchedule?['endTime'];

                AppRoutes.pushScreen(
                  context: context,
                  child: ClassQuizConfigScreen(
                    onSave: (classId, {startTime, endTime}) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        controller.setClassSchedule(
                          classId,
                          startTime: startTime,
                          endTime: endTime,
                        );
                      });
                    },
                    classroom: chosenClass,
                    initialStartTime: rawStart is Timestamp ? rawStart.toDate() : (rawStart is DateTime ? rawStart : null),
                    initialEndTime: rawEnd is Timestamp ? rawEnd.toDate() : (rawEnd is DateTime ? rawEnd : null),
                  ),
                );
              } else {
                AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
              }
            },
            backgroundColor: Theme.of(context).primaryColor,
            borderRadius: BorderRadius.circular(6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('select').toTitleCase(),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
      alignment: Alignment.center,
    );
  }

  Future<void> navigateToQuestionManagement() async {
    if (controller.studyProgram.value == null) return;
    AppRoutes.pushScreen(
      context: context,
      child: QuizQuestionManagementScreen(
        program: controller.studyProgram.value!,
        questions: controller.quizQuestions,
        onSave: (q) => controller.quizQuestions.assignAll(q),
      ),
    );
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
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub, letterSpacing: 0.2),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: maxLines == 1 ? 40 : null,
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} ${title.toLowerCase()}...',
              borderRadius: 6,
              bgColor: inputBg,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchOption(String title, RxBool rxVal, Color inputBg, Color borderColor) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: inputBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface),
          ),
          Obx(
            () => Transform.scale(
              scale: 0.8,
              child: CupertinoSwitch(
                value: rxVal.value,
                activeColor: Theme.of(context).primaryColor,
                onChanged: (val) => rxVal.value = val,
              ),
            ),
          ),
        ],
      ),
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.pink.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Remix.question_answer_line, color: Colors.pink, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('quiz_details'),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: textMain),
                    ),
                    Text(AppHelper.translate('enter_quiz_information'), style: TextStyle(fontSize: 11, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _futuristicFormBuilderField(
            'title',
            AppHelper.translate('title'),
            controller.titleController,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 12),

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
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 40,
                            child: Obx(
                              () => DropdownSearchFieldWidget<Module>(
                                labelText: '',
                                hintText: AppHelper.translate('select_module'),
                                selectedValue: controller.selectedModule.value,
                                asyncItems: (filter) async => controller.modules,
                                itemAsString: (item) => item.title ?? 'Unknown Module',
                                dropdownBuilder: (context, selectedItem) => Text(
                                  selectedItem?.title ?? AppHelper.translate('select_module'),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) async {
                                  controller.selectedModule.value = item;
                                  await controller.loadLearningUnits(isUserTriggered: true);
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('learning_unit')}*",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 40,
                            child: Obx(
                              () => DropdownSearchFieldWidget<LearningUnit>(
                                labelText: '',
                                hintText: AppHelper.translate('select_learning_unit'),
                                selectedValue: controller.selectedLearningUnit.value,
                                asyncItems: (filter) async => controller.learningUnits,
                                itemAsString: (item) => item.title ?? 'Unknown Unit',
                                dropdownBuilder: (context, selectedItem) => Text(
                                  selectedItem?.title ?? AppHelper.translate('select_learning_unit'),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) async {
                                  controller.selectedLearningUnit.value = item;
                                  await controller.loadClasses();
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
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
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 40,
                          child: Obx(
                            () => DropdownSearchFieldWidget<Module>(
                              labelText: '',
                              hintText: AppHelper.translate('select_module'),
                              selectedValue: controller.selectedModule.value,
                              asyncItems: (filter) async => controller.modules,
                              itemAsString: (item) => item.title ?? 'Unknown Module',
                              dropdownBuilder: (context, selectedItem) => Text(
                                selectedItem?.title ?? AppHelper.translate('select_module'),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) async {
                                controller.selectedModule.value = item;
                                await controller.loadLearningUnits(isUserTriggered: true);
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('learning_unit')}*",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: textSub),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 40,
                          child: Obx(
                            () => DropdownSearchFieldWidget<LearningUnit>(
                              labelText: '',
                              hintText: AppHelper.translate('select_learning_unit'),
                              selectedValue: controller.selectedLearningUnit.value,
                              asyncItems: (filter) async => controller.learningUnits,
                              itemAsString: (item) => item.title ?? 'Unknown Unit',
                              dropdownBuilder: (context, selectedItem) => Text(
                                selectedItem?.title ?? AppHelper.translate('select_learning_unit'),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) async {
                                controller.selectedLearningUnit.value = item;
                                await controller.loadClasses();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 12),

          _futuristicFormBuilderField('instruction', AppHelper.translate('instruction'), controller.instructionController, maxLines: 3, textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 20),

          // Settings Section
          Text(
            AppHelper.translate('quiz_settings').toUpperCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 0.5),
          ),
          const SizedBox(height: 12),

          isDesktop
              ? Row(
                  children: [
                    Expanded(
                      child: _futuristicFormBuilderField(
                        'number_of_questions',
                        AppHelper.translate('number_of_questions'),
                        controller.numberOfQuestionsController,
                        type: TextInputType.number,
                        textSub: textSub,
                        inputBg: inputBg,
                        validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _futuristicFormBuilderField(
                        'duration',
                        AppHelper.translate('duration_minutes'),
                        controller.durationController,
                        type: TextInputType.number,
                        textSub: textSub,
                        inputBg: inputBg,
                        hint: 'e.g., 30',
                        validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _futuristicFormBuilderField(
                      'number_of_questions',
                      AppHelper.translate('number_of_questions'),
                      controller.numberOfQuestionsController,
                      type: TextInputType.number,
                      textSub: textSub,
                      inputBg: inputBg,
                      validator: FormBuilderValidators.compose([FormBuilderValidators.required(errorText: AppHelper.translate('required')), FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                    ),
                    const SizedBox(height: 12),
                    _futuristicFormBuilderField(
                      'duration',
                      AppHelper.translate('duration_minutes'),
                      controller.durationController,
                      type: TextInputType.number,
                      textSub: textSub,
                      inputBg: inputBg,
                      hint: 'e.g., 30',
                      validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                    ),
                  ],
                ),
          const SizedBox(height: 12),

          isDesktop
              ? Row(
                  children: [
                    Expanded(
                      child: _futuristicFormBuilderField(
                        'number_of_attempts',
                        AppHelper.translate('attempts'),
                        controller.numberOfAttemptsController,
                        type: TextInputType.number,
                        textSub: textSub,
                        inputBg: inputBg,
                        validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _futuristicFormBuilderField(
                        'passing_grade',
                        AppHelper.translate('passing_grade'),
                        controller.passingGradeController,
                        type: TextInputType.number,
                        textSub: textSub,
                        inputBg: inputBg,
                        hint: '0 - 100',
                        validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(0)]),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _futuristicFormBuilderField(
                      'number_of_attempts',
                      AppHelper.translate('attempts'),
                      controller.numberOfAttemptsController,
                      type: TextInputType.number,
                      textSub: textSub,
                      inputBg: inputBg,
                      validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(1)]),
                    ),
                    const SizedBox(height: 12),
                    _futuristicFormBuilderField(
                      'passing_grade',
                      AppHelper.translate('passing_grade'),
                      controller.passingGradeController,
                      type: TextInputType.number,
                      textSub: textSub,
                      inputBg: inputBg,
                      hint: '0 - 100',
                      validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(0)]),
                    ),
                  ],
                ),
          const SizedBox(height: 16),

          _buildSwitchOption(AppHelper.translate('randomize_questions').toSentenceCase(), controller.randomQuestion, inputBg, borderColor),
          const SizedBox(height: 8),
          _buildSwitchOption(AppHelper.translate('enable_question_timer').toSentenceCase(), controller.questionTimer, inputBg, borderColor),
          const SizedBox(height: 8),
          _buildSwitchOption(AppHelper.translate('enable_suspicious_protection').toSentenceCase(), controller.suspiciousProtection, inputBg, borderColor),
          Obx(() {
            if (controller.suspiciousProtection.value) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _futuristicFormBuilderField(
                  'suspicious_tolerance',
                  AppHelper.translate('suspicious_tolerance'),
                  controller.suspiciousToleranceController,
                  type: TextInputType.number,
                  textSub: textSub,
                  inputBg: inputBg,
                  validator: FormBuilderValidators.compose([FormBuilderValidators.numeric(), FormBuilderValidators.min(0)]),
                ),
              );
            }
            return const SizedBox.shrink();
          }),
          const SizedBox(height: 20),

          // Questions Info Section
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? primaryColor.withOpacity(0.1) : primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: primaryColor.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('quiz_questions'),
                      style: TextStyle(fontSize: 10, color: primaryColor, fontWeight: FontWeight.w500, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 2),
                    Obx(
                      () => Text(
                        '${controller.quizQuestions.length} ${AppHelper.translate('questions_added')}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                      ),
                    ),
                  ],
                ),
                DynamicButton(
                  onTap: navigateToQuestionManagement,
                  builder: (isHovered) => Row(
                    children: [
                      const Icon(Remix.equalizer_line, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate('manage').toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  backgroundColor: primaryColor,
                  hoverColor: primaryColor.withOpacity(0.8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 16),

          // Class Assignment Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('class_assignment').toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 0.5),
              ),
              DynamicButton(
                onTap: () => showClassSelectionDialog(context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.add_line, color: Colors.white, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate('add_class').toTitleCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                backgroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Obx(
            () => Column(
              children: [
                for (var entry in controller.classSchedules.entries)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              controller.classes.firstWhereOrNull((c) => c.id == entry.key)?.name ?? '...',
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: textMain),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () async {
                                    final selectedClass = controller.classes.firstWhere(
                                      (c) => c.id == entry.key,
                                      orElse: () => ClassroomModel(id: entry.key, name: 'Unknown Class'),
                                    );
                                    final rawStart = entry.value['startTime'];
                                    final rawEnd = entry.value['endTime'];
                                    AppRoutes.pushScreen(
                                      context: context,
                                      child: ClassQuizConfigScreen(
                                        onSave: (classId, {startTime, endTime}) {
                                          WidgetsBinding.instance.addPostFrameCallback((_) {
                                            controller.setClassSchedule(classId, startTime: startTime, endTime: endTime);
                                          });
                                        },
                                        classroom: selectedClass,
                                        initialStartTime: rawStart is Timestamp ? rawStart.toDate() : (rawStart is DateTime ? rawStart : null),
                                        initialEndTime: rawEnd is Timestamp ? rawEnd.toDate() : (rawEnd is DateTime ? rawEnd : null),
                                      ),
                                    );
                                  },
                                  child: Icon(Remix.edit_line, color: primaryColor, size: 16),
                                ),
                                const SizedBox(width: 12),
                                InkWell(
                                  onTap: () {
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      controller.classSchedules.remove(entry.key);
                                      controller.classSchedules.refresh();
                                    });
                                  },
                                  child: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 16),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${AppHelper.translate('schedule').toTitleCase()}: ${AppHelper.dateFormat(timestamp: entry.value['startTime'], format: 'dd MMM yyyy, hh:mm a')} - ${AppHelper.dateFormat(timestamp: entry.value['endTime'], format: 'dd MMM yyyy, hh:mm a')}',
                          style: TextStyle(fontSize: 10, color: textSub),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Action Button
          SizedBox(
            width: double.infinity,
            height: 40,
            child: Obx(
              () => DynamicButton(
                onTap: () {
                  controller.saveData(context);
                },
                backgroundColor: primaryColor,
                borderRadius: BorderRadius.circular(6),
                isLoading: controller.isLoading.value,
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate(widget.activity == null ? 'add_quiz' : 'update_quiz').toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1.0),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 14),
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
        iconTheme: IconThemeData(color: textMain, size: 20),
        centerTitle: true,
        title: Text(
          AppHelper.translate(widget.activity == null ? 'add_quiz' : 'edit_quiz').toUpperCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 1.0),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 16 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 24 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 40),
                    child: FormBuilder(
                      key: controller.formKey,
                      child: bodyContent(),
                    ),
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
}
