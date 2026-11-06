import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:material_tag_editor/tag_editor.dart';

// --- TAMBAHAN IMPORT UNTUK MARKDOWN LATEX ---
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
// ---------------------------------------------

import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/tag_chip_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart'; // Ditambahkan untuk loading dialog
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_bottomshet.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:word_search_safety/word_search_safety.dart';

import '../components/question_text_area.dart';
import '../controllers/question_form_controller.dart';

class QuestionFormScreen extends StatefulWidget {
  final QuestionModel? question;
  final QuestionGroupModel? initialGroup;
  const QuestionFormScreen({super.key, this.question, this.initialGroup});

  @override
  State<QuestionFormScreen> createState() => _QuestionFormScreenState();
}

class _QuestionFormScreenState extends State<QuestionFormScreen> {
  late String tag;
  late QuestionFormController formController;
  UserModel? get user => Get.find<UserController>().userData.value;

  @override
  void initState() {
    tag = widget.question == null ? 'add_question' : widget.question!.id;
    formController = Get.put(
      QuestionFormController(question: widget.question, initialGroup: widget.initialGroup, context: context),
      tag: tag,
    );
    super.initState();
  }

  @override
  void dispose() {
    Get.delete<QuestionFormController>(tag: tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            widget.question == null ? AppHelper.translate('add_question').toTitleCase() : AppHelper.translate('edit_question').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                children: [
                  questionField(),
                  const SizedBox(height: kSpacing),
                  Wrap(
                    runSpacing: kSpacing * 2,
                    children: [
                      if (user?.role == 'admin') ...[
                        FractionallySizedBox(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: _subjectTeacher(),
                          ),
                        ),
                      ],
                      FractionallySizedBox(
                        widthFactor: ResponsiveBuilder.isMobile(context) ? 1 : 0.5,
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: _groupField()),
                      ),
                      FractionallySizedBox(
                        widthFactor: ResponsiveBuilder.isMobile(context) ? 1 : 0.5,
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: _typeField()),
                      ),
                      if (formController.questionType.value == QuestionType.mcqMultipleAnswer || formController.questionType.value == QuestionType.mcqSingleAnswer)
                        FractionallySizedBox(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(kSpacing),
                            child: mcqOptionField(),
                          ),
                        ),
                      if (formController.questionType.value == QuestionType.crossWord)
                        FractionallySizedBox(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(kSpacing),
                            child: crossWordField(),
                          ),
                        ),
                      if (formController.questionType.value == QuestionType.subjective)
                        FractionallySizedBox(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(kSpacing),
                            child: subjectiveField(),
                          ),
                        ),
                      FractionallySizedBox(
                        widthFactor: ResponsiveBuilder.isMobile(context) ? 1 : 0.5,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: FormBuilderTextField(
                            name: 'mark',
                            controller: formController.mark,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              hintText: AppHelper.translate('mark').toSentenceCase(),
                              labelText: AppHelper.translate('mark').toTitleCase(),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: AppDecoration.inputTextStyle(context),
                          ),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: ResponsiveBuilder.isMobile(context) ? 1 : 0.5,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: FormBuilderTextField(
                            name: 'timer',
                            controller: formController.timer,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              hintText: '${AppHelper.translate('timer').toSentenceCase()} in second',
                              labelText: AppHelper.translate('timer').toTitleCase(),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: AppDecoration.inputTextStyle(context),
                          ),
                        ),
                      ),

                      // --- WIDGET EXPLANATION ---
                      FractionallySizedBox(
                        widthFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          child: Obx(() {
                            final isEditing = formController.isEditingExplanation.value;
                            final text = formController.explanation.text;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(AppHelper.translate('explanation').toTitleCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                                    IconButton(
                                      icon: Icon(isEditing ? Icons.check_circle : Icons.edit_outlined, color: isEditing ? Colors.green : Theme.of(context).colorScheme.primary),
                                      tooltip: isEditing ? AppHelper.translate("save_changes") : 'Edit Explanation',
                                      onPressed: () => formController.toggleEditExplanation(),
                                      iconSize: 20,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (isEditing)
                                  FormBuilderTextField(
                                    name: 'explanation',
                                    controller: formController.explanation,
                                    maxLines: null,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      hintText: '${AppHelper.translate('explanation').toSentenceCase()} (Markdown & LaTeX)',
                                    ),
                                    style: AppDecoration.inputTextStyle(context),
                                  )
                                else
                                  GestureDetector(
                                    onTap: () => formController.toggleEditExplanation(),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).scaffoldBackgroundColor,
                                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: MarkdownBody(
                                        data: text.isNotEmpty ? text : '*No explanation provided. Tap to edit.*',
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                        styleSheet: MarkdownStyleSheet(p: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: text.isEmpty ? Colors.grey : null)),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                      child: DynamicButton(
                        isLoading: formController.isLoading.value,
                        onTap: formController.isLoading.value ? null : () => formController.saveData(context),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        builder: (isHovered) => Text(
                          AppHelper.translate('save').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isHovered ? Colors.white70 : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget questionField() {
    return QuestionTextArea(
      controller: formController,
      hintText: AppHelper.translate('question_content'),
    );
  }

  Widget _subjectTeacher() => DropdownSearchFieldWidget<UserModel?>(
    labelText: AppHelper.translate('teacher').toTitleCase(),
    hintText: AppHelper.translate('select_teacher').toSentenceCase(),
    selectedValue: formController.selectedTeacher.value,
    asyncItems: (filter) async {
      List<UserModel?> data = [];
      data.addAll(await UserService.getUserByType('teacher'));
      data.sort((a, b) => (a?.name ?? '').compareTo((b?.name ?? '')));
      return data;
    },
    itemAsString: (UserModel? item) => item?.name ?? '',
    onChanged: (item) {
      formController.selectedTeacher.value = item;
      // Kosongkan folder saat ganti guru agar list foldernya menyesuaikan dengan guru tsb
      formController.questionGroup.value = null;
    },
    compareFn: (i, s) => i?.id == s?.id,
  );

  // ---> TOMBOL HIERARKI FOLDER DENGAN INDIKATOR MODERN SOFT <---
  Widget _groupField() {
    final theme = Theme.of(context);

    return Obx(() {
      final selectedGroup = formController.questionGroup.value;
      final bool hasGroup = selectedGroup != null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${AppHelper.translate('group').toTitleCase()}*',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
              if (hasGroup)
                GestureDetector(
                  onTap: () => formController.questionGroup.value = null,
                  child: Text(
                    AppHelper.translate('reset_to_root') ?? 'Reset ke Root',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _showGroupSelectorDialog(context),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: hasGroup ? const Color(0xFFFFFBEB) : theme.canvasColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasGroup ? const Color(0xFFFDE68A) : theme.dividerColor.withOpacity(0.35),
                  width: hasGroup ? 1.2 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: hasGroup ? const Color(0xFFFEF3C7) : Colors.grey.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      hasGroup ? EvaIcons.folder : EvaIcons.folderOutline,
                      size: 18,
                      color: hasGroup ? const Color(0xFFD97706) : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      selectedGroup?.title ?? AppHelper.translate('select_group').toSentenceCase(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: hasGroup ? FontWeight.w600 : FontWeight.normal,
                        color: hasGroup ? theme.colorScheme.onSurface : Colors.grey.shade500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    EvaIcons.chevronDownOutline,
                    size: 18,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  // --- DIALOG PEMILIHAN FOLDER BERHIERARKI ---
  void _showGroupSelectorDialog(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await formController.getAllPotentialParents();

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // Tutup loading

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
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
                  formController.questionGroup.value = null; // Memilih root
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
                          Text(AppHelper.translate("main_directory"), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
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
                    formController.questionGroup.value = node.group;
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

  Widget _typeField() => DropdownSearchFieldWidget<QuestionType>(
    labelText: '${AppHelper.translate('type').toTitleCase()}*',
    hintText: AppHelper.translate('select_question_type').toSentenceCase(),
    selectedValue: formController.questionType.value,
    asyncItems: (filter) async => QuestionType.values.toList(),
    itemAsString: (QuestionType item) => QuestionModel.questionTypeText(item) ?? '',
    onChanged: (item) => formController.questionType.value = item,
    compareFn: (i, s) => i == s,
  );

  Widget _mcqBestAnswerField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: () => AppBottomSheet.show(context: context, child: bestAnswerSelect()),
        child: Container(
          height: 48,
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(10)),
          child: Text(formController.mcqBestAnswer.isEmpty ? AppHelper.translate('select_best_answer').toSentenceCase() : getMcqBestAnswerText(), style: Theme.of(context).textTheme.bodySmall),
        ),
      ),
    ],
  );

  Widget mcqOptionField() => Obx(
    () => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text(AppHelper.translate('options').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...formController.mcqOptions.map((option) {
              int index = formController.mcqOptions.indexOf(option);
              final isEditing = formController.editingOptionId.value == option.id;
              final textCtrl = formController.mcqOptionsText[option.id]!;

              return Padding(
                key: ValueKey(option.id),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: isEditing
                          ? FormBuilderTextField(
                              name: 'option_${option.id}',
                              controller: textCtrl,
                              maxLines: null,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                hintText: '${AppHelper.translate('option').toSentenceCase()} #${index + 1} (Markdown & LaTeX)',
                              ),
                              style: AppDecoration.inputTextStyle(context),
                            )
                          : GestureDetector(
                              onTap: () => formController.toggleEditOption(option.id!),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: MarkdownBody(
                                  data: textCtrl.text.isNotEmpty ? textCtrl.text : '*Empty Option. Tap to edit.*',
                                  builders: {'latex': LatexElementBuilder()},
                                  extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                  styleSheet: MarkdownStyleSheet(p: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: textCtrl.text.isEmpty ? Colors.grey : null)),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isEditing ? AppHelper.translate("save_changes") : 'Edit Option',
                      icon: Icon(isEditing ? Icons.check_circle : Icons.edit_outlined, color: isEditing ? Colors.green : Theme.of(context).colorScheme.primary, size: 24),
                      onPressed: () => formController.toggleEditOption(option.id!),
                      iconSize: 20,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Delete Option',
                      iconSize: 20,
                      onPressed: () {
                        formController.mcqOptionsText.remove(option.id);
                        formController.mcqOptions.removeAt(index);
                        formController.mcqBestAnswer.remove(option.id);
                      },
                      icon: const Icon(Icons.delete_outlined, color: Colors.red, size: 24),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 10),
        DynamicButton(
          onTap: () {
            String id = AppHelper.generateRandomString(10);
            formController.mcqOptionsText[id] = TextEditingController();
            formController.mcqOptions.add(McqOptionModel(id: id, text: ''));
            formController.toggleEditOption(id);
          },
          backgroundColor: Theme.of(context).colorScheme.primary,
          hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
          builder: (isHovered) => Text(
            AppHelper.translate(formController.mcqOptionsText.isEmpty ? 'add_option' : 'add_more').toSentenceCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: isHovered ? Colors.white70 : Colors.white),
          ),
        ),
        if (formController.mcqOptions.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(AppHelper.translate('best_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _mcqBestAnswerField(),
        ],
      ],
    ),
  );

  Widget crossWordField() => Obx(
    () => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${AppHelper.translate('grid_number').toSentenceCase()}: ${formController.crossWordGrid.value.toInt()}', style: Theme.of(context).textTheme.bodySmall),
            Text(
              '${formController.crossWordGrid.value.toInt()} x ${formController.crossWordGrid.value.toInt()}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
          ],
        ),
        Slider(
          value: formController.crossWordGrid.value,
          label: '${formController.crossWordGrid.value.toInt()}',
          onChanged: (value) {
            formController.crossWordGrid.value = value;
          },
          divisions: 15,
          min: 5,
          max: 20,
        ),
        Text(
          AppHelper.translate("choose_appropriate_grid_number"),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(AppHelper.translate("variations_count", args: [formController.numVariations.value.toString()]), style: Theme.of(context).textTheme.bodySmall),
            SizedBox(
              height: 40,
              child: ToggleButtons(
                isSelected: List.generate(4, (index) => formController.numVariations.value == index + 1),
                onPressed: (index) => formController.numVariations.value = index + 1,
                borderRadius: BorderRadius.circular(8),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 30),
                children: const [Text('1'), Text('2'), Text('3'), Text('4')],
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),
        Text(AppHelper.translate('list_of_crossword_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 10),
        TagEditor(
          controller: formController.crossWordAnswerController,
          length: formController.crossWordAnswer.length,
          delimiters: const [',', ' '],
          hasAddButton: false,
          minTextFieldWidth: 120,
          tagSpacing: 10,
          textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
          inputDecoration: InputDecoration(
            hintText: AppHelper.translate('crossword_answer').toSentenceCase(),
          ),
          resetTextOnSubmitted: true,
          onSubmitted: (newValue) {
            if (newValue.trim() == '') return;
            if (newValue.length > formController.crossWordGrid.value.toInt()) {
              AppSnackbar.error(context, "Word '${newValue}' is too long for grid size ${formController.crossWordGrid.value.toInt()}");
              return;
            }
            if (formController.crossWordAnswer.contains(newValue.toLowerCase())) {
              AppSnackbar.error(context, "Word already added");
              return;
            }
            formController.crossWordAnswer.add(newValue.toLowerCase());
          },
          onTagChanged: (newValue) {
            if (newValue.trim() == '') return;
            if (newValue.length > formController.crossWordGrid.value.toInt()) {
              AppSnackbar.error(context, "Word '${newValue}' is too long for grid size ${formController.crossWordGrid.value.toInt()}");
              return;
            }
            if (formController.crossWordAnswer.contains(newValue.toLowerCase())) {
              AppSnackbar.error(context, "Word already added");
              return;
            }
            formController.crossWordAnswer.add(newValue.toLowerCase());
          },
          tagBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TagChipWidget(
              index: index,
              label: formController.crossWordAnswer[index],
              onDeleted: (index) {
                formController.crossWordAnswer.removeAt(index);
              },
            ),
          ),
        ),

        const SizedBox(height: 30),
        if (formController.crossWordAnswer.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("grid_previews"), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
              if (!formController.isGenerating.value)
                TextButton.icon(
                  onPressed: () => formController.resetAndRegenerate(),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(AppHelper.translate('regenerate').toSentenceCase()),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (formController.isGenerating.value)
            const Center(
              child: Padding(padding: EdgeInsets.all(20), child: LoadingAnimationWidget()),
            ),
          if (!formController.isGenerating.value && formController.previewGrids.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final bool isMobile = ResponsiveBuilder.isMobile(context) || constraints.maxWidth < 600;
                final double spacing = 20.0;
                final double itemWidth = isMobile ? constraints.maxWidth : (constraints.maxWidth - spacing) / 2;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: List.generate(formController.previewGrids.length, (index) {
                    return SizedBox(
                      width: itemWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("variation_index", args: [(index + 1).toString()]),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 5),
                          _buildSinglePreviewGrid(index, itemWidth),
                        ],
                      ),
                    );
                  }),
                );
              },
            ),
          ],
        ],
      ],
    ),
  );

  Widget _buildSinglePreviewGrid(int index, double width) {
    if (index >= formController.previewGrids.length) return const SizedBox();
    if (index >= formController.notFoundWordsList.length) return const SizedBox();

    var currentGrid = formController.previewGrids[index];
    List<String> missing = formController.notFoundWordsList[index];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (missing.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(8),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                border: Border.all(color: Colors.orange),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("missing_words_warning"),
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: missing
                        .map(
                          (word) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            color: Colors.white,
                            child: Text(word, style: const TextStyle(fontSize: 10)),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          if (currentGrid.isEmpty)
            Padding(
              padding: EdgeInsets.all(20),
              child: Text(AppHelper.translate("could_not_generate"), style: TextStyle(color: Colors.red, fontSize: 12)),
            )
          else
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                double gridSize = constraints.maxWidth;
                int numBoxPerRow = formController.crossWordGrid.value.toInt();
                final double space = gridSize / numBoxPerRow;
                final Offset spacing = Offset(space, space);

                return SizedBox(
                  width: gridSize,
                  height: gridSize,
                  child: Container(
                    decoration: BoxDecoration(color: Theme.of(context).cardColor),
                    child: CustomPaint(
                      painter: CrosswordPreviewPainter(
                        letters: currentGrid,
                        solvedLocations: formController.solvedLocationsList[index],
                        spacing: spacing,
                        textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: (space * 0.6).clamp(10, 20),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      size: Size(gridSize, gridSize),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget subjectiveField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 20),
      Row(
        children: [
          Checkbox(value: formController.subjectiveAutoValidate.value, onChanged: (value) => formController.subjectiveAutoValidate.value = value ?? false),
          const SizedBox(width: 10),
          Text(AppHelper.translate('auto_validate'), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      if (formController.subjectiveAutoValidate.value)
        Container(
          padding: const EdgeInsets.all(10),
          color: Colors.white,
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${AppHelper.translate('possible_answer').toSentenceCase()}*', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13)),
              const SizedBox(height: 8),
              TagEditor(
                controller: formController.subjectiveAnswerController,
                length: formController.subjectiveAnswer.length,
                delimiters: const [','],
                hasAddButton: false,
                minTextFieldWidth: 120,
                tagSpacing: 10,
                textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                inputDecoration: InputDecoration(
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                    borderSide: const BorderSide(color: Colors.transparent),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                    borderSide: const BorderSide(color: Colors.transparent),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                    borderSide: const BorderSide(color: Colors.transparent),
                  ),
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 0),
                  hintText: AppHelper.translate('tag').toSentenceCase(),
                ),
                resetTextOnSubmitted: true,
                onSubmitted: (newValue) {
                  if (formController.subjectiveAnswer.contains(newValue.toLowerCase()) || newValue == '') return;
                  formController.subjectiveAnswer.add(newValue.toLowerCase());
                },
                onTagChanged: (newValue) {
                  if (formController.subjectiveAnswer.contains(newValue.toLowerCase()) || newValue == '') return;
                  formController.subjectiveAnswer.add(newValue.toLowerCase());
                },
                tagBuilder: (context, index) => TagChipWidget(
                  index: index,
                  label: formController.subjectiveAnswer[index],
                  onDeleted: (index) {
                    formController.subjectiveAnswer.removeAt(index);
                  },
                ),
              ),
            ],
          ),
        ),
      Row(
        children: [
          Checkbox(value: formController.subjectiveAllowFileUpload.value, onChanged: (value) => formController.subjectiveAllowFileUpload.value = value ?? false),
          const SizedBox(width: 10),
          Text(AppHelper.translate('allow_file_upload'), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ],
  );

  Widget bestAnswerSelect() => Obx(
    () => SingleChildScrollView(
      child: Container(
        margin: const EdgeInsets.all(5),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
        child: Column(
          children: formController.mcqOptions.map((element) {
            if (formController.mcqOptionsText[element.id]?.text == '') return const SizedBox();
            return CheckboxListTile(
              contentPadding: const EdgeInsets.all(0),
              controlAffinity: ListTileControlAffinity.leading,
              title: MarkdownBody(
                data: formController.mcqOptionsText[element.id]?.text ?? '',
                styleSheet: MarkdownStyleSheet(p: Theme.of(context).textTheme.bodySmall),
                builders: {'latex': LatexElementBuilder()},
                extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
              ),
              value: formController.mcqBestAnswer.contains(element.id),
              selected: formController.mcqBestAnswer.contains(element.id),
              onChanged: (value) {
                if (formController.questionType.value == null) return;
                if (formController.questionType.value == QuestionType.mcqMultipleAnswer) {
                  if (value == true && !formController.mcqBestAnswer.contains(element.id)) {
                    formController.mcqBestAnswer.add(element.id ?? 'xxx');
                  }
                  if (value == false && formController.mcqBestAnswer.contains(element.id)) {
                    formController.mcqBestAnswer.remove(element.id);
                  }
                }
                if (formController.questionType.value == QuestionType.mcqSingleAnswer) {
                  formController.mcqBestAnswer.value = [element.id ?? ''];
                }
              },
            );
          }).toList(),
        ),
      ),
    ),
  );

  String getMcqBestAnswerText() {
    List<String> bestAnswerText = [];
    bestAnswerText = formController.mcqBestAnswer.map((answer) => 'Option #${formController.mcqOptions.indexWhere((option) => option.id == answer) + 1}').toList();
    bestAnswerText.sort((a, b) => a.compareTo(b));
    return bestAnswerText.join(', ');
  }
}

class CrosswordPreviewPainter extends CustomPainter {
  final List<List<String>> letters;
  final List<WSLocation> solvedLocations;
  final Offset spacing;
  final TextStyle? textStyle;

  CrosswordPreviewPainter({
    required this.letters,
    required this.solvedLocations,
    required this.spacing,
    this.textStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paintLine = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final paintHighlight = Paint()
      ..color = Colors.green.withOpacity(0.3)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = spacing.dx * 0.6;

    for (var location in solvedLocations) {
      int startX = location.x;
      int startY = location.y;
      int endX = startX;
      int endY = startY;
      int length = location.overlap - 1;

      switch (location.orientation) {
        case WSOrientation.horizontal:
          endX += length;
          break;
        case WSOrientation.horizontalBack:
          endX -= length;
          break;
        case WSOrientation.vertical:
          endY += length;
          break;
        case WSOrientation.verticalUp:
          endY -= length;
          break;
        case WSOrientation.diagonal:
          endX += length;
          endY += length;
          break;
        case WSOrientation.diagonalUp:
          endX += length;
          endY -= length;
          break;
        case WSOrientation.diagonalBack:
          endX -= length;
          endY += length;
          break;
        case WSOrientation.diagonalUpBack:
          endX -= length;
          endY -= length;
          break;
      }

      final p1 = Offset((startX * spacing.dx) + (spacing.dx / 2), (startY * spacing.dy) + (spacing.dy / 2));
      final p2 = Offset((endX * spacing.dx) + (spacing.dx / 2), (endY * spacing.dy) + (spacing.dy / 2));

      canvas.drawLine(p1, p2, paintHighlight);
    }

    for (int y = 0; y < letters.length; y++) {
      for (int x = 0; x < letters[y].length; x++) {
        final rect = Rect.fromLTWH(x * spacing.dx, y * spacing.dy, spacing.dx, spacing.dy);
        canvas.drawRect(rect, paintLine);

        String char = letters[y][x];
        if (char.isNotEmpty) {
          final textSpan = TextSpan(
            text: char.toUpperCase(),
            style: textStyle ?? const TextStyle(fontSize: 16),
          );
          final textPainter = TextPainter(
            text: textSpan,
            textDirection: TextDirection.ltr,
          );
          textPainter.layout();

          final offset = Offset(
            rect.left + (rect.width - textPainter.width) / 2,
            rect.top + (rect.height - textPainter.height) / 2,
          );
          textPainter.paint(canvas, offset);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
