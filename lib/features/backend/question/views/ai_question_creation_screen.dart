import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/helpers/question_helper.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/services/user_service.dart';
import '../controllers/ai_question_creation_controller.dart';

class AiQuestionCreationScreen extends StatefulWidget {
  const AiQuestionCreationScreen({super.key});

  @override
  State<AiQuestionCreationScreen> createState() => _AiQuestionCreationScreenState();
}

class _AiQuestionCreationScreenState extends State<AiQuestionCreationScreen> {
  final controller = Get.put(AiQuestionCreationController());
  final user = Get.find<UserController>().userData.value;

  @override
  void dispose() {
    Get.delete<AiQuestionCreationController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('ai_creation_questions').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        body: controller.isLoading.value
            ? const LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),

                child: Container(
                  padding: EdgeInsets.all(kSpacing * 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('prompt').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      FormBuilderTextField(
                        name: 'topic',
                        controller: controller.topicController,
                        maxLines: 4,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate('enter_your_prompt').toSentenceCase(),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${AppHelper.translate('number_of_questions').toTitleCase()} (${controller.numQuestions.value})',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Slider(
                        value: controller.numQuestions.value.toDouble(),
                        thumbColor: Theme.of(context).canvasColor,
                        inactiveColor: Theme.of(context).canvasColor,
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: controller.numQuestions.value.toString(),
                        onChanged: (value) => controller.numQuestions.value = value.round(),
                      ),
                      const SizedBox(height: 16),
                      if (user?.role == 'admin') ...[
                        const SizedBox(height: 16),
                        DropdownSearchFieldWidget<UserModel?>(
                          labelText: AppHelper.translate('teacher').toTitleCase(),
                          hintText: AppHelper.translate('select_teacher').toSentenceCase(),
                          selectedValue: controller.selectedTeacher.value,
                          asyncItems: (filter) async {
                            List<UserModel?> data = [];
                            data.addAll(await UserService.getUserByType('teacher'));
                            data.sort((a, b) => (a?.name ?? '').compareTo((b?.name ?? '')));
                            return data;
                          },
                          itemAsString: (UserModel? item) => item?.name ?? '',
                          onChanged: (item) {
                            controller.selectedTeacher.value = item;
                            controller.selectedQuestionGroup.value = null;
                          },
                          compareFn: (i, s) => i?.id == s?.id,
                        ),
                      ],
                      const SizedBox(height: 16),
                      DropdownSearchFieldWidget<QuestionGroupModel>(
                        labelText: '${AppHelper.translate('group').toTitleCase()}*',
                        hintText: AppHelper.translate('select_group').toSentenceCase(),
                        selectedValue: controller.selectedQuestionGroup.value,
                        asyncItems: (filter) async => QuestionHelper.getQuestionGroupList(controller.selectedTeacher.value?.id ?? user!.id!),
                        itemAsString: (QuestionGroupModel item) => item.title ?? '',
                        onChanged: (item) => controller.selectedQuestionGroup.value = item,
                        compareFn: (i, s) => i.id == s.id,
                      ),
                      const SizedBox(height: 16),
                      DropdownSearchFieldWidget<String>(
                        labelText: AppHelper.translate('language').toTitleCase(),
                        hintText: AppHelper.translate('select_language').toSentenceCase(),
                        selectedValue: controller.selectedLanguage.value,
                        asyncItems: (p0) async => ['English', 'Indonesian'],
                        itemAsString: (p0) => p0,
                        onChanged: (item) => controller.setLanguage(item!),
                        compareFn: (i, s) => i == s,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppHelper.translate('question_types').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: QuestionType.values.where((type) => type != QuestionType.crossWord).map((type) {
                          return FilterChip(
                            backgroundColor: Theme.of(context).cardColor,
                            showCheckmark: false,
                            selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 13, color: controller.selectedQuestionTypes.contains(type) ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),

                            shape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.circular(30)),
                            side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                            label: Text(QuestionModel.questionTypeText(type) ?? ''),
                            selected: controller.selectedQuestionTypes.contains(type),
                            onSelected: (selected) => controller.toggleQuestionType(type),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      DynamicButton(
                        onTap: controller.isGenerating.value ? null : () => controller.generateQuestions(context),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        builder: (isHovered) => controller.isGenerating.value
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                AppHelper.translate('generate_questions').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                  color: isHovered ? Colors.white70 : Colors.white,
                                ),
                              ),
                      ),
                      if (controller.errorMessage.value.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          controller.errorMessage.value,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: Colors.red,
                          ),
                        ),
                      ],
                      if (controller.isGenerating.value) ...[
                        const SizedBox(height: 24),
                        LinearProgressIndicator(
                          backgroundColor: Theme.of(context).canvasColor,
                          value: controller.progress.value > 0 ? controller.progress.value / controller.getExpectedQuestionCount().$2 : 0.0,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${AppHelper.translate('generating_questions')}: ${controller.progress.value} of ${controller.getExpectedQuestionCount().$2}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
                        ),
                      ],
                      if (controller.generatedQuestions.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          AppHelper.translate('generated_questions').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: controller.generatedQuestions.length,
                          itemBuilder: (context, index) {
                            final question = controller.generatedQuestions[index];
                            final contentData = question.questionContent!.first['data'];
                            final displayContent = contentData != null && contentData.isNotEmpty ? contentData : 'Generating...';
                            return Obx(
                              () => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(kBorderRadius),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${AppHelper.translate('question')} ${index + 1}',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          if (controller.questionGeneratingStatus[question.id]?.value == true) ...[
                                            const SizedBox(width: 8),
                                            const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                          ],
                                        ],
                                      ),

                                      const SizedBox(height: 8),
                                      Text(
                                        '${AppHelper.translate('type')}: ${QuestionModel.questionTypeText(question.questionType)}',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                      ),
                                      const SizedBox(height: 8),
                                      Markdown(
                                        data: displayContent,
                                        padding: EdgeInsets.zero,
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                                          p: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                                        ),
                                      ),
                                      if (question.mcqOptions!.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          AppHelper.translate('options').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                        ),
                                        ...question.mcqOptions!.asMap().entries.map((entry) {
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4),
                                            child: Row(
                                              children: [
                                                Obx(
                                                  () => Checkbox(
                                                    value: controller.mcqBestAnswers[question.id]!.contains(entry.value.id),
                                                    onChanged: (value) {
                                                      if (value == null) return;
                                                      controller.updateMcqBestAnswer(question.id, entry.value.id!, value);
                                                    },
                                                  ),
                                                ),
                                                Expanded(child: Text(entry.value.text ?? '')),
                                              ],
                                            ),
                                          );
                                        }),
                                      ],
                                      if (question.subjectivePossibleAnswers!.isNotEmpty) ...[
                                        const SizedBox(height: kSpacing * 2),
                                        Text(
                                          AppHelper.translate('possible_answers').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                        ),
                                        Text(
                                          question.subjectivePossibleAnswers!.join(', '),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                        ),
                                      ],
                                      const SizedBox(height: kSpacing * 2),
                                      FormBuilderTextField(
                                        name: 'mark_${question.id}',
                                        controller: controller.markControllers[question.id]!,
                                        decoration: AppDecoration.customInputDecoration(
                                          context,
                                          hintText: AppHelper.translate('mark').toSentenceCase(),
                                          labelText: AppHelper.translate('mark').toTitleCase(),
                                        ),
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                        style: AppDecoration.inputTextStyle(context),
                                      ),
                                      const SizedBox(height: kSpacing * 2),
                                      FormBuilderTextField(
                                        name: 'explanation_${question.id}',
                                        controller: controller.explanationControllers[question.id]!,
                                        maxLines: 4,
                                        decoration: AppDecoration.customInputDecoration(
                                          context,
                                          hintText: AppHelper.translate('explanation').toSentenceCase(),
                                          labelText: AppHelper.translate('explanation').toTitleCase(),
                                        ),
                                        style: AppDecoration.inputTextStyle(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.topRight,
                          child: DynamicButton(
                            onTap: controller.isSaving.value || controller.isGenerating.value ? null : () => controller.saveQuestions(context),
                            backgroundColor: controller.isGenerating.value ? Colors.grey : Theme.of(context).colorScheme.primary,
                            hoverColor: controller.isGenerating.value ? Colors.grey.withOpacity(0.8) : Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            builder: (isHovered) => controller.isSaving.value
                                ? const CircularProgressIndicator(color: Colors.white)
                                : Text(
                                    AppHelper.translate('save_questions').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      color: isHovered ? Colors.white70 : Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
