import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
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
        // 🔹 1. Kurangi padding luar agar bisa full-width di HP
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate("select_folder"), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        contentPadding: const EdgeInsets.only(top: 16, bottom: 8),
        content: SizedBox(
          // 🔹 2. Set lebar ke 600 (di desktop/tablet max 600px, di mobile otomatis menyesuaikan lebar layar minus insetPadding)
          width: 600,
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              InkWell(
                onTap: () {
                  controller.selectedQuestionGroup.value = null;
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
            'Import Questions',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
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
                            // Kosongkan group saat ganti guru agar hierarkinya menyesuaikan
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

                      const SizedBox(height: 30),

                      if (controller.importedQuestions.isEmpty) ...[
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
                              Text(AppHelper.translate("upload_excel_format"), style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 10),
                              Text(
                                'Pro Tip: Use Markdown inside cells for styling! (e.g., **bold**, *italic*)\nAlt+Enter handles newlines perfectly.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.green.shade700, fontWeight: FontWeight.bold, height: 1.5),
                              ),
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

                        const SizedBox(height: 30),

                        Row(
                          children: [
                            Expanded(child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.3))),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                'OR PASTE CSV / ARRAY',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.grey.shade500),
                              ),
                            ),
                            Expanded(child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.3))),
                          ],
                        ),

                        const SizedBox(height: 20),

                        TextField(
                          controller: controller.csvTextController,
                          maxLines: 8,
                          style: AppDecoration.inputTextStyle(context),
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            hintText: 'Paste comma-separated or tab-separated (from Sheets) values here...\n\nFormat: Type, Content, Mark, Timer, Opt1, Opt2, Opt3, Opt4, Opt5, Opt6, Answers, Explanation',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerRight,
                          child: DynamicButton(
                            onTap: () => controller.processCsvInput(context),
                            backgroundColor: Theme.of(context).primaryColor,
                            builder: (isHovered) => const Text(
                              'Process Text',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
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
                        Text(
                          AppHelper.translate("preview_imported_questions", args: [controller.importedQuestions.length.toString()]),
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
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

                            return Obx(
                              () {
                                final isEditing = controller.editingIndex.value == index;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 15),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).scaffoldBackgroundColor,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: isEditing ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.2)),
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
                                          Text(AppHelper.translate("mark_timer_format", args: [q.mark.toString(), q.timer.toString()]), style: Theme.of(context).textTheme.bodySmall),
                                        ],
                                      ),
                                      const SizedBox(height: 10),

                                      if (isEditing && controller.activeQuillController != null)
                                        Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            border: Border.all(color: Theme.of(context).dividerColor),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              SingleChildScrollView(
                                                scrollDirection: Axis.horizontal,
                                                child: quill.QuillSimpleToolbar(
                                                  controller: controller.activeQuillController!,
                                                  config: const quill.QuillSimpleToolbarConfig(
                                                    showFontFamily: false,
                                                    showFontSize: false,
                                                    showColorButton: false,
                                                    showBackgroundColorButton: false,
                                                    showSearchButton: false,
                                                    showRedo: false,
                                                    showUndo: false,
                                                  ),
                                                ),
                                              ),
                                              Divider(height: 1, color: Theme.of(context).dividerColor),
                                              Container(
                                                height: 200,
                                                padding: const EdgeInsets.all(12),
                                                child: quill.QuillEditor(
                                                  controller: controller.activeQuillController!,
                                                  focusNode: FocusNode(),
                                                  scrollController: ScrollController(),
                                                  config: quill.QuillEditorConfig(
                                                    autoFocus: true,
                                                    padding: EdgeInsets.zero,
                                                    customStyles: quill.DefaultStyles(
                                                      paragraph: quill.DefaultTextBlockStyle(
                                                        Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, letterSpacing: 0.1),
                                                        const quill.HorizontalSpacing(0, 0),
                                                        const quill.VerticalSpacing(8, 0),
                                                        const quill.VerticalSpacing(0, 0),
                                                        null,
                                                      ),
                                                      placeHolder: quill.DefaultTextBlockStyle(
                                                        Theme.of(context).textTheme.bodySmall!.copyWith(
                                                          fontSize: 13,
                                                          letterSpacing: 0.1,
                                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                                        ),
                                                        const quill.HorizontalSpacing(0, 0),
                                                        const quill.VerticalSpacing(8, 0),
                                                        const quill.VerticalSpacing(0, 0),
                                                        null,
                                                      ),
                                                      lists: quill.DefaultListBlockStyle(
                                                        Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, letterSpacing: 0.1),
                                                        const quill.HorizontalSpacing(0, 0),
                                                        const quill.VerticalSpacing(8, 0),
                                                        const quill.VerticalSpacing(0, 4),
                                                        null,
                                                        null,
                                                        numberPointWidthBuilder: quill.TextBlockUtils.defaultNumberPointWidthBuilder,
                                                      ),
                                                    ),
                                                    maxHeight: 300,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade50,
                                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                                                  border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5))),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    TextButton(
                                                      onPressed: controller.cancelEditing,
                                                      child: Text(AppHelper.translate("cancel"), style: TextStyle(fontSize: 13)),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    ElevatedButton(
                                                      onPressed: controller.saveEditing,
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Theme.of(context).primaryColor,
                                                        foregroundColor: Colors.white,
                                                      ),
                                                      child: const Text('Save Changes', style: TextStyle(fontSize: 13)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: MarkdownBody(
                                                data: rawText.trim(),
                                                styleSheet: MarkdownStyleSheet(
                                                  p: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                                                ),
                                                builders: {
                                                  'latex': LatexElementBuilder(),
                                                },
                                                extensionSet: md.ExtensionSet(
                                                  [LatexBlockSyntax()],
                                                  [LatexInlineSyntax()],
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: Icon(Icons.edit_note, color: Theme.of(context).primaryColor),
                                              tooltip: 'Edit Question Content',
                                              onPressed: () => controller.startEditing(index),
                                            ),
                                          ],
                                        ),

                                      const SizedBox(height: 12),

                                      if (q.mcqOptions != null && q.mcqOptions!.isNotEmpty)
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: q.mcqOptions!.asMap().entries.map((entry) {
                                            int index = entry.key;
                                            var opt = entry.value;
                                            bool isCorrect = q.mcqAnswers?.contains(opt.id) ?? false;

                                            String letter = String.fromCharCode(65 + index);

                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 10),
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                              decoration: BoxDecoration(
                                                color: isCorrect ? Colors.green.withOpacity(0.08) : Theme.of(context).cardColor,
                                                border: Border.all(
                                                  color: isCorrect ? Colors.green.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.2),
                                                ),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '$letter.',
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      color: isCorrect ? Colors.green.shade700 : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: MarkdownBody(
                                                      data: opt.text ?? '',
                                                      styleSheet: MarkdownStyleSheet(
                                                        p: TextStyle(
                                                          color: isCorrect ? Colors.green.shade900 : Theme.of(context).colorScheme.onSurface,
                                                          fontSize: 13,
                                                          height: 1.4,
                                                        ),
                                                      ),
                                                      builders: {
                                                        'latex': LatexElementBuilder(),
                                                      },
                                                      extensionSet: md.ExtensionSet(
                                                        [LatexBlockSyntax()],
                                                        [LatexInlineSyntax()],
                                                      ),
                                                    ),
                                                  ),
                                                  if (isCorrect) ...[
                                                    const SizedBox(width: 8),
                                                    Icon(Icons.check_circle, color: Colors.green.shade600, size: 18),
                                                  ],
                                                ],
                                              ),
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
                                ? const SizedBox(height: 20, width: 20, child: LoadingAnimationWidget())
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
