import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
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
  final QuestionGroupModel? initialGroup;
  const AiQuestionCreationScreen({super.key, this.initialGroup});

  @override
  State<AiQuestionCreationScreen> createState() => _AiQuestionCreationScreenState();
}

class _AiQuestionCreationScreenState extends State<AiQuestionCreationScreen> {
  late final AiQuestionCreationController controller;
  final user = Get.find<UserController>().userData.value;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AiQuestionCreationController(initialGroup: widget.initialGroup));
  }

  @override
  void dispose() {
    Get.delete<AiQuestionCreationController>();
    super.dispose();
  }

  // --- DIALOG PEMILIHAN FOLDER BERHIERARKI ---
  void _showGroupSelectorDialog(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents();

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // Tutup loading

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate("select_folder"), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        contentPadding: const EdgeInsets.only(top: 16, bottom: 8),
        content: SizedBox(
          width: 600,
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              InkWell(
                onTap: () {
                  controller.selectedQuestionGroup.value = null; // Memilih root
                  Navigator.pop(dialogCtx);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Row(
                    children: [
                      Icon(EvaIcons.homeOutline, color: Theme.of(context).colorScheme.primary, size: 22),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppHelper.translate("root_home"), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          Text(AppHelper.translate("main_directory"), style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (potentialParents.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Text(AppHelper.translate("no_folders_available"), style: TextStyle(color: Colors.grey, fontSize: 12)),
                ),
              ...potentialParents.map(
                (node) => InkWell(
                  onTap: () {
                    controller.selectedQuestionGroup.value = node.group;
                    Navigator.pop(dialogCtx);
                  },
                  child: Padding(
                    padding: EdgeInsets.only(left: 24.0 + (node.depth * 24.0), right: 24, top: 12, bottom: 12),
                    child: Row(
                      children: [
                        if (node.depth > 0) ...[Icon(EvaIcons.cornerDownRightOutline, color: Colors.grey.withOpacity(0.5), size: 18), const SizedBox(width: 8)],
                        const Icon(EvaIcons.folderOutline, color: Color(0xFFFFB020), size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            node.group.title ?? 'Untitled',
                            style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('ai_creation_questions').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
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
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).shadowColor.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('prompt').toTitleCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 20),
                      Text(
                        '${AppHelper.translate('number_of_questions').toTitleCase()} (${controller.numQuestions.value})',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Slider(
                        value: controller.numQuestions.value.toDouble(),
                        thumbColor: Theme.of(context).colorScheme.primary,
                        activeColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        inactiveColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: controller.numQuestions.value.toString(),
                        onChanged: (value) => controller.numQuestions.value = value.round(),
                      ),
                      const SizedBox(height: 20),
                      if (user?.role == 'admin') ...[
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
                            // Reset folder
                            controller.selectedQuestionGroup.value = null;
                          },
                          compareFn: (i, s) => i?.id == s?.id,
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ---> PENGGANTIAN DROPDOWN MENJADI TOMBOL HIERARKI FOLDER <---
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AppHelper.translate('group').toTitleCase()}*',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: () => _showGroupSelectorDialog(context),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: Theme.of(context).canvasColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Obx(
                                      () => Text(
                                        controller.selectedQuestionGroup.value?.title ?? AppHelper.translate('select_group').toSentenceCase(),
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: controller.selectedQuestionGroup.value == null ? Colors.grey.shade500 : Theme.of(context).colorScheme.onSurface,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  Icon(EvaIcons.folderOutline, size: 20, color: Colors.grey.shade500),
                                ],
                              ),
                            ),
                          ),
                        ],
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
                      const SizedBox(height: 20),
                      Text(
                        AppHelper.translate('question_types').toTitleCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: QuestionType.values.where((type) => type != QuestionType.crossWord).map((type) {
                          return FilterChip(
                            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                            showCheckmark: false,
                            selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.9),
                            labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500, fontSize: 13, color: controller.selectedQuestionTypes.contains(type) ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.circular(30)),
                            side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                            label: Text(QuestionModel.questionTypeText(type) ?? ''),
                            selected: controller.selectedQuestionTypes.contains(type),
                            onSelected: (selected) => controller.toggleQuestionType(type),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                      DynamicButton(
                        onTap: controller.isGenerating.value ? null : () => controller.generateQuestions(context),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        builder: (isHovered) => controller.isGenerating.value && controller.generatedQuestions.isEmpty
                            ? const SizedBox(width: 20, height: 20, child: LoadingAnimationWidget())
                            : Text(
                                AppHelper.translate('generate_questions').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: isHovered ? Colors.white70 : Colors.white),
                              ),
                      ),

                      if (controller.isGenerating.value) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(kBorderRadius),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      controller.generationStatus.value,
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.primary),
                                    ),
                                  ),
                                  Text(
                                    '${controller.progress.value} / ${controller.numQuestions.value}',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  minHeight: 8,
                                  backgroundColor: Theme.of(context).canvasColor,
                                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                                  value: controller.progress.value > 0 ? controller.progress.value / controller.numQuestions.value : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (controller.errorMessage.value.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          controller.errorMessage.value,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Colors.red.shade400),
                        ),
                      ],

                      if (controller.generatedQuestions.isNotEmpty) ...[
                        const SizedBox(height: 32),
                        Divider(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                        const SizedBox(height: 16),
                        Text(
                          AppHelper.translate('generated_questions').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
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

                            return Obx(() {
                              final isCardGenerating = controller.questionGeneratingStatus[question.id]?.value == true;
                              final isEditing = controller.editingQuestionIds.contains(question.id);

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 300),
                                  opacity: isCardGenerating ? 0.6 : 1.0,
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).scaffoldBackgroundColor,
                                      borderRadius: BorderRadius.circular(kBorderRadius),
                                      border: Border.all(
                                        color: isEditing ? Theme.of(context).colorScheme.primary : (isCardGenerating ? Theme.of(context).colorScheme.primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.3)),
                                        width: isEditing ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Header Row with Edit Button
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                'Q${index + 1}',
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                isCardGenerating ? 'Drafting...' : (QuestionModel.questionTypeText(question.questionType) ?? ''),
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                                              ),
                                            ),
                                            if (isCardGenerating) SizedBox(width: 16, height: 16, child: LoadingAnimationWidget()),
                                            if (!isCardGenerating)
                                              IconButton(
                                                icon: Icon(isEditing ? Icons.check_circle : Icons.edit_note),
                                                color: isEditing ? Colors.green : Theme.of(context).colorScheme.primary,
                                                tooltip: isEditing ? AppHelper.translate("save_changes") : 'Edit Question',
                                                onPressed: () => controller.toggleEditMode(question.id!),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),

                                        // --- QUESTION CONTENT (MARKDOWN / TEXTFIELD) ---
                                        if (isEditing)
                                          TextField(
                                            controller: controller.contentControllers[question.id],
                                            maxLines: null,
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                                            decoration: InputDecoration(
                                              labelText: 'Question Content (Markdown & LaTeX)',
                                              border: OutlineInputBorder(),
                                            ),
                                          )
                                        else
                                          Markdown(
                                            data: displayContent,
                                            padding: EdgeInsets.zero,
                                            shrinkWrap: true,
                                            physics: const NeverScrollableScrollPhysics(),
                                            builders: {'latex': LatexElementBuilder()},
                                            extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                                              p: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                fontSize: 13,
                                                height: 1.5,
                                                fontStyle: isCardGenerating ? FontStyle.italic : FontStyle.normal,
                                                color: isCardGenerating ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5) : null,
                                              ),
                                            ),
                                          ),

                                        // --- MCQ OPTIONS (MARKDOWN / TEXTFIELD) ---
                                        if (!isCardGenerating && question.mcqOptions!.isNotEmpty) ...[
                                          const SizedBox(height: 16),
                                          Text(
                                            AppHelper.translate('options').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(height: 8),
                                          ...question.mcqOptions!.asMap().entries.map((entry) {
                                            int optIndex = entry.key;
                                            return Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 4),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Theme.of(context).cardColor,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Obx(
                                                      () => Checkbox(
                                                        activeColor: Theme.of(context).colorScheme.primary,
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                                        value: controller.mcqBestAnswers[question.id]!.contains(entry.value.id),
                                                        onChanged: (value) {
                                                          if (value == null) return;
                                                          controller.updateMcqBestAnswer(question.id, entry.value.id!, value);
                                                        },
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Padding(
                                                        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                                                        child: isEditing
                                                            ? TextField(
                                                                controller: controller.optionControllers[question.id]![optIndex],
                                                                maxLines: null,
                                                                decoration: const InputDecoration(
                                                                  isDense: true,
                                                                  border: InputBorder.none,
                                                                  hintText: 'Option Text...',
                                                                ),
                                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                                                              )
                                                            : MarkdownBody(
                                                                data: entry.value.text ?? '',
                                                                styleSheet: MarkdownStyleSheet(
                                                                  p: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                                                                ),
                                                                builders: {'latex': LatexElementBuilder()},
                                                                extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }),
                                        ],

                                        // --- SUBJECTIVE OPTIONS ---
                                        if (!isCardGenerating && question.subjectivePossibleAnswers!.isNotEmpty) ...[
                                          const SizedBox(height: 16),
                                          Text(
                                            AppHelper.translate('possible_answers').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 6,
                                            children: question.subjectivePossibleAnswers!
                                                .map(
                                                  (answer) => Chip(
                                                    label: Text(answer, style: const TextStyle(fontSize: 12)),
                                                    backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.05),
                                                    side: BorderSide.none,
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                        ],

                                        const SizedBox(height: 20),

                                        // --- MARK & EXPLANATION ---
                                        if (isEditing)
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              SizedBox(
                                                width: 80,
                                                child: TextField(
                                                  controller: controller.markControllers[question.id]!,
                                                  decoration: AppDecoration.customInputDecoration(context, labelText: AppHelper.translate('mark').toTitleCase()),
                                                  keyboardType: TextInputType.number,
                                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                                  style: AppDecoration.inputTextStyle(context),
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Expanded(
                                                child: TextField(
                                                  controller: controller.explanationControllers[question.id]!,
                                                  maxLines: null,
                                                  decoration: AppDecoration.customInputDecoration(context, labelText: 'Explanation (Markdown/LaTeX)'),
                                                  style: AppDecoration.inputTextStyle(context),
                                                ),
                                              ),
                                            ],
                                          )
                                        else if (!isCardGenerating)
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text('${AppHelper.translate('mark').toTitleCase()}: ', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                                                  Text('${question.mark ?? 1}', style: Theme.of(context).textTheme.bodySmall),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Text('${AppHelper.translate('explanation').toTitleCase()}:', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                                              const SizedBox(height: 6),
                                              Container(
                                                width: double.infinity,
                                                padding: const EdgeInsets.all(12),
                                                decoration: BoxDecoration(
                                                  color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                                                ),
                                                child: MarkdownBody(
                                                  data: (question.explanation != null && question.explanation!.isNotEmpty) ? question.explanation! : '*No explanation provided*',
                                                  styleSheet: MarkdownStyleSheet(
                                                    p: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                                                  ),
                                                  builders: {'latex': LatexElementBuilder()},
                                                  extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            });
                          },
                        ),
                        if (!controller.isGenerating.value) ...[
                          const SizedBox(height: 24),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: DynamicButton(
                              onTap: controller.isSaving.value ? null : () => controller.saveQuestions(context),
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                              builder: (isHovered) => controller.isSaving.value
                                  ? const SizedBox(width: 20, height: 20, child: LoadingAnimationWidget())
                                  : Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                      child: Text(
                                        AppHelper.translate('save_questions').toSentenceCase(),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: isHovered ? Colors.white70 : Colors.white),
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
