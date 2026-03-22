import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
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

import '../controllers/question_import_controller.dart';

class QuestionImportScreen extends StatefulWidget {
  const QuestionImportScreen({super.key});

  @override
  State<QuestionImportScreen> createState() => _QuestionImportScreenState();
}

class _QuestionImportScreenState extends State<QuestionImportScreen> {
  final controller = Get.put(QuestionImportController());
  final user = Get.find<UserController>().userData.value;

  @override
  void dispose() {
    Get.delete<QuestionImportController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            'Import Questions',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (controller.importedQuestions.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_sweep, color: Colors.red),
                tooltip: 'Clear Import',
                onPressed: () => controller.clearSelection(),
              ),
          ],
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
                      if (user?.role == 'admin') ...[
                        DropdownSearchFieldWidget<UserModel?>(
                          labelText: AppHelper.translate('teacher').toTitleCase(),
                          hintText: AppHelper.translate('select_teacher').toSentenceCase(),
                          selectedValue: controller.selectedTeacher.value,
                          asyncItems: (filter) async {
                            List<UserModel?> data = await UserService.getUserByType('teacher');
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
                        const SizedBox(height: 16),
                      ],

                      DropdownSearchFieldWidget<QuestionGroupModel>(
                        labelText: '${AppHelper.translate('group').toTitleCase()}*',
                        hintText: AppHelper.translate('select_group').toSentenceCase(),
                        selectedValue: controller.selectedQuestionGroup.value,
                        asyncItems: (filter) async => QuestionHelper.getQuestionGroupList(controller.selectedTeacher.value?.id ?? user!.id!),
                        itemAsString: (QuestionGroupModel item) => item.title ?? '',
                        onChanged: (item) => controller.selectedQuestionGroup.value = item,
                        compareFn: (i, s) => i.id == s.id,
                      ),

                      const SizedBox(height: 30),

                      if (controller.selectedFile.value == null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(30),
                          decoration: BoxDecoration(
                            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.5), style: BorderStyle.solid, width: 2),
                            borderRadius: BorderRadius.circular(15),
                            color: Theme.of(context).primaryColor.withOpacity(0.05),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.upload_file, size: 50, color: Theme.of(context).primaryColor),
                              const SizedBox(height: 15),
                              Text('Upload Excel Format (.xlsx)', style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 10),
                              Text(
                                'MCQ Answers: Enter option numbers (e.g., 1 or 1|3)\nSubjective Answers: Enter possible tags (e.g., math|science)',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600, height: 1.5),
                              ),
                              const SizedBox(height: 24),

                              Wrap(
                                spacing: 16,
                                runSpacing: 16,
                                alignment: WrapAlignment.center,
                                children: [
                                  InkWell(
                                    onTap: () => controller.downloadTemplate(context),
                                    borderRadius: BorderRadius.circular(kBorderRadius),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                                        borderRadius: BorderRadius.circular(kBorderRadius),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.download, size: 18, color: Theme.of(context).primaryColor),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Download Template',
                                            style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  DynamicButton(
                                    onTap: () => controller.pickExcelFile(context),
                                    backgroundColor: Theme.of(context).primaryColor,
                                    builder: (isHovered) => const Text(
                                      'Select File',
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (controller.errorMessage.value.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          controller.errorMessage.value,
                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                      ],

                      if (controller.importedQuestions.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Divider(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                        const SizedBox(height: 10),
                        Text('Preview Imported Questions (${controller.importedQuestions.length})', style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 15),

                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: controller.importedQuestions.length,
                          itemBuilder: (context, index) {
                            final q = controller.importedQuestions[index];

                            String rawText = "Content Error";
                            if (q.questionContent != null && q.questionContent!.isNotEmpty) {
                              rawText = q.questionContent!.first['data'] as String;
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 15),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context).scaffoldBackgroundColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Chip(
                                        label: Text(QuestionModel.questionTypeText(q.questionType) ?? 'Unknown', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                        backgroundColor: Theme.of(context).primaryColor,
                                        side: BorderSide.none,
                                      ),
                                      Text('Mark: ${q.mark} | Timer: ${q.timer}s', style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(rawText.trim(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                                  const SizedBox(height: 12),

                                  if (q.mcqOptions != null && q.mcqOptions!.isNotEmpty)
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: q.mcqOptions!.map((opt) {
                                        bool isCorrect = q.mcqAnswers?.contains(opt.id) ?? false;
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: isCorrect ? Colors.green.withOpacity(0.1) : Theme.of(context).cardColor,
                                            border: Border.all(color: isCorrect ? Colors.green : Theme.of(context).dividerColor.withOpacity(0.3)),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(opt.text ?? '', style: TextStyle(color: isCorrect ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface, fontSize: 13)),
                                        );
                                      }).toList(),
                                    ),

                                  if (q.questionType == QuestionType.subjective)
                                    Text(
                                      'Possible Answers: ${q.subjectivePossibleAnswers!.join(', ')}',
                                      style: const TextStyle(color: Colors.green, fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 20),
                        Align(
                          alignment: Alignment.bottomRight,
                          child: DynamicButton(
                            onTap: controller.isSaving.value ? null : () => controller.saveQuestions(context),
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            builder: (isHovered) => controller.isSaving.value
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white))
                                : const Text(
                                    'Confirm & Save',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
