import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:material_tag_editor/tag_editor.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/helpers/question_helper.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/tag_chip_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_bottomshet.dart';

import '../components/question_text_area.dart';
import '../controllers/question_form_controller.dart';

class ImagePickerSheet extends StatelessWidget {
  final Function()? cameraTap;
  final Function()? galleryTap;
  const ImagePickerSheet({super.key, this.cameraTap, this.galleryTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(onPressed: cameraTap, icon: const Icon(Remix.camera_line)),
            IconButton(onPressed: galleryTap, icon: const Icon(Remix.image_line)),
          ],
        ),
      ),
    );
  }
}

class QuestionFormScreen extends StatefulWidget {
  final QuestionModel? question;
  const QuestionFormScreen({super.key, this.question});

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
      QuestionFormController(question: widget.question, context: context),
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Padding(
              padding: EdgeInsets.all(kSpacing),
              child: Column(
                children: [
                  questionField(),
                  SizedBox(height: kSpacing),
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
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: FormBuilderTextField(
                          name: 'explanation',
                          controller: formController.explanation,
                          maxLines: 4,
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            hintText: AppHelper.translate('explanation').toSentenceCase(),
                            labelText: AppHelper.translate('explanation').toTitleCase(),
                          ),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: kSpacing * 2),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                      child: DynamicButton(
                        onTap: formController.isLoading.value ? null : () => formController.saveData(context),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                        builder: (isHovered) => formController.isLoading.value
                            ? const LoadingAnimationWidget(
                                height: 24,
                              )
                            : Text(
                                AppHelper.translate('save').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
    },
    compareFn: (i, s) => i?.id == s?.id,
  );

  Widget _groupField() => DropdownSearchFieldWidget<QuestionGroupModel>(
    labelText: '${AppHelper.translate('group').toTitleCase()}*',
    hintText: AppHelper.translate('select_group').toSentenceCase(),
    selectedValue: formController.questionGroup.value,
    asyncItems: (filter) async => QuestionHelper.getQuestionGroupList(formController.selectedTeacher.value?.id ?? user!.id!),
    itemAsString: (QuestionGroupModel item) => item.title ?? '',
    onChanged: (item) => formController.questionGroup.value = item,
    compareFn: (i, s) => i.id == s.id,
  );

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
      GestureDetector(
        onTap: () => AppBottomSheet.show(context: context, child: bestAnswerSelect()),
        child: Container(
          height: 48,
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(10)),
          child: Text(formController.mcqBestAnswer.isEmpty ? AppHelper.translate('select_best_answer').toSentenceCase() : getMcqBestAnswerText(), style: Theme.of(context).textTheme.bodyMedium),
        ),
      ),
    ],
  );

  Widget mcqOptionField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 20),
      Text(AppHelper.translate('options').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...formController.mcqOptions.map((option) {
            int index = formController.mcqOptions.indexOf(option);
            return Padding(
              key: ValueKey(option.id),
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: FormBuilderTextField(
                      name: 'option_${option.id}',
                      controller: formController.mcqOptionsText[option.id],
                      maxLines: 2,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        hintText: '${AppHelper.translate('option').toSentenceCase()} #${index + 1}',
                      ),
                      style: AppDecoration.inputTextStyle(context),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: IconButton(
                      onPressed: () {
                        formController.mcqOptionsText.remove(option.id);
                        formController.mcqOptions.removeAt(index);
                        formController.mcqBestAnswer.remove(option.id);
                      },
                      icon: const Icon(Icons.delete_outlined, color: Colors.red, size: 20),
                    ),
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
        },
        backgroundColor: Theme.of(context).colorScheme.primary,
        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
        builder: (isHovered) => Text(
          AppHelper.translate(formController.mcqOptionsText.isEmpty ? 'add_option' : 'add_more').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: isHovered ? Colors.white70 : Colors.white),
        ),
      ),
      if (formController.mcqOptions.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(AppHelper.translate('best_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        _mcqBestAnswerField(),
      ],
    ],
  );

  Widget crossWordField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 20),
      Text('${AppHelper.translate('grid_number').toSentenceCase()}: ${formController.crossWordGrid.value.toInt()}', style: Theme.of(context).textTheme.bodyMedium),
      Slider(
        value: formController.crossWordGrid.value,
        label: '${formController.crossWordGrid.value}',
        onChanged: (value) {
          formController.crossWordGrid.value = value;
          formController.crossWordAnswer.clear();
        },
        divisions: 15,
        min: 5,
        max: 20,
      ),
      Text(
        'Choose appropriate grid number for difficulty purposes, number of character in answer must not > grid number',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
      ),
      const SizedBox(height: 20),
      Text(AppHelper.translate('list_of_crossword_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 10),
      TagEditor(
        controller: formController.crossWordAnswerController,
        length: formController.crossWordAnswer.length,
        delimiters: const [',', ' '],
        hasAddButton: false,
        minTextFieldWidth: 120,
        tagSpacing: 10,
        textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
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
          hintText: AppHelper.translate('crossword_answer').toSentenceCase(),
        ),
        resetTextOnSubmitted: true,
        onSubmitted: (newValue) {
          if (formController.crossWordAnswer.contains(newValue.toLowerCase()) || newValue == '' || newValue.length > formController.crossWordGrid.value) return;
          formController.crossWordAnswer.add(newValue.toLowerCase());
        },
        onTagChanged: (newValue) {
          if (formController.crossWordAnswer.contains(newValue.toLowerCase()) || newValue == '' || newValue.length > formController.crossWordGrid.value) return;
          formController.crossWordAnswer.add(newValue.toLowerCase());
        },
        tagBuilder: (context, index) => TagChipWidget(
          index: index,
          label: formController.crossWordAnswer[index],
          onDeleted: (index) {
            formController.crossWordAnswer.removeAt(index);
          },
        ),
      ),
    ],
  );

  Widget subjectiveField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 20),
      Row(
        children: [
          Checkbox(value: formController.subjectiveAutoValidate.value, onChanged: (value) => formController.subjectiveAutoValidate.value = value ?? false),
          const SizedBox(width: 10),
          Text(AppHelper.translate('auto_validate'), style: Theme.of(context).textTheme.bodyMedium),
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
              Text('${AppHelper.translate('possible_answer').toSentenceCase()}*', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14)),
              const SizedBox(height: 8),
              TagEditor(
                controller: formController.subjectiveAnswerController,
                length: formController.subjectiveAnswer.length,
                delimiters: const [','],
                hasAddButton: false,
                minTextFieldWidth: 120,
                tagSpacing: 10,
                textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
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
          Text(AppHelper.translate('allow_file_upload'), style: Theme.of(context).textTheme.bodyMedium),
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
              title: Text(formController.mcqOptionsText[element.id]?.text ?? '', style: Theme.of(context).textTheme.bodyMedium),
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
