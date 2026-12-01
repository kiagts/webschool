import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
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
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';

import '../controllers/question_import_controller.dart';

class QuestionImportScreen extends StatefulWidget {
  final QuestionGroupModel? initialGroup;
  const QuestionImportScreen({super.key, this.initialGroup});

  @override
  State<QuestionImportScreen> createState() => _QuestionImportScreenState();
}

class _QuestionImportScreenState extends State<QuestionImportScreen> {
  late final QuestionImportController controller;
  final user = Get.find<UserController>().userData.value;

  // --- MODERN MINIMALIST PALETTE (Aligned with QuestionListScreen) ---
  static const Color _primarySoft = Color(0xFF4F46E5); // Indigo
  static const Color _successSoft = Color(0xFF10B981); // Emerald
  static const Color _dangerSoft = Color(0xFFF43F5E); // Rose
  static const Color _warningSoft = Color(0xFFF59E0B); // Amber
  static const Color _orangeSoft = Color(0xFFF97316); // Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

  @override
  void initState() {
    super.initState();
    controller = Get.put(QuestionImportController(initialGroup: widget.initialGroup));
  }

  @override
  void dispose() {
    Get.delete<QuestionImportController>();
    super.dispose();
  }

  Future<void> _showGroupSelectorDialog(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents();

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate("select_folder"),
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: _textPrimary),
        ),
        contentPadding: const EdgeInsets.only(top: 12, bottom: 8),
        content: SizedBox(
          width: 560,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: potentialParents.isEmpty ? 2 : potentialParents.length + 1,
              itemBuilder: (ctx, idx) {
                if (idx == 0) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () {
                          controller.selectedQuestionGroup.value = null;
                          Navigator.pop(dialogCtx);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                          child: Row(
                            children: [
                              const Icon(Remix.home_4_line, color: _primarySoft, size: 19),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppHelper.translate("root_home"),
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: _textPrimary),
                                  ),
                                  Text(
                                    AppHelper.translate("main_directory"),
                                    style: TextStyle(fontSize: 10.5, color: _textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(height: 1, color: _borderColor),
                    ],
                  );
                }

                if (potentialParents.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    child: Text(
                      AppHelper.translate("no_folders_available"),
                      style: TextStyle(color: _textSecondary, fontSize: 11.5),
                    ),
                  );
                }

                final node = potentialParents[idx - 1];
                return InkWell(
                  onTap: () {
                    controller.selectedQuestionGroup.value = node.group;
                    Navigator.pop(dialogCtx);
                  },
                  child: Padding(
                    padding: EdgeInsets.only(left: 20.0 + (node.depth * 18.0), right: 20, top: 10, bottom: 10),
                    child: Row(
                      children: [
                        if (node.depth > 0) ...[
                          Icon(Remix.corner_down_right_line, color: _textSecondary, size: 14),
                          const SizedBox(width: 6),
                        ],
                        const Icon(Remix.folder_2_fill, color: _warningSoft, size: 17),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            node.group.title ?? AppHelper.translate('untitled'),
                            style: TextStyle(
                              fontSize: 12,
                              color: _textPrimary,
                              fontWeight: FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("cancel"),
              style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _minimalInputDecoration({
    String? hintText,
    String? labelText,
  }) {
    return InputDecoration(
      isDense: true,
      hintText: hintText,
      labelText: labelText,
      hintStyle: TextStyle(fontSize: 11.5, color: _textSecondary),
      labelStyle: TextStyle(fontSize: 11.5, color: _textSecondary),
      filled: true,
      fillColor: _scaffoldBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
      ),
    );
  }

  Widget _buildCompactIconAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? iconColor,
    Color? backgroundColor,
    Color? borderColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: backgroundColor ?? _cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor ?? _borderColor),
          ),
          child: Icon(icon, size: 16, color: iconColor ?? _textPrimary),
        ),
      ),
    );
  }

  Widget _buildSmartPromptHelperCard(BuildContext context) {
    return Obx(() {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Remix.sparkling_2_line, color: _primarySoft, size: 17),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('smart_ai_format_assistant_title'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        AppHelper.translate('smart_ai_format_assistant_desc'),
                        style: TextStyle(
                          fontSize: 11,
                          color: _textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Builder(
              builder: (ctx) {
                final bool isMob = !ResponsiveBuilder.isDesktop(ctx);

                final copyBtn = InkWell(
                  onTap: () => controller.copyAiFormatPrompt(ctx),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: isMob ? double.infinity : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8.5),
                    decoration: BoxDecoration(
                      color: _primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: isMob ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Remix.file_copy_2_line, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            AppHelper.translate('copy_format_prompt'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                final wordBtn = InkWell(
                  onTap: () => controller.pickWordOrPdfForPromptOrImport(ctx),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: isMob ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Remix.file_word_2_line, size: 14, color: _primarySoft),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            AppHelper.translate('upload_word_pdf_to_prompt'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                final customBtn = InkWell(
                  onTap: () => controller.showPromptCustomization.value = !controller.showPromptCustomization.value,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: isMob ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          controller.showPromptCustomization.value ? Remix.arrow_up_s_line : Remix.equalizer_line,
                          size: 14,
                          color: _textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            controller.showPromptCustomization.value ? AppHelper.translate('close_options') : AppHelper.translate('customize_prompt'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildStepChip('1', AppHelper.translate('step_1_copy_prompt')),
                          const SizedBox(width: 6),
                          _buildStepChip('2', AppHelper.translate('step_2_paste_to_ai')),
                          const SizedBox(width: 6),
                          _buildStepChip('3', AppHelper.translate('step_3_paste_result')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 11),
                    if (isMob)
                      Row(
                        children: [
                          Expanded(child: copyBtn),
                          const SizedBox(width: 6),
                          _buildCompactIconAction(
                            icon: Remix.file_word_2_line,
                            tooltip: AppHelper.translate('upload_word_pdf_to_prompt'),
                            iconColor: _primarySoft,
                            onTap: () => controller.pickWordOrPdfForPromptOrImport(ctx),
                          ),
                          const SizedBox(width: 6),
                          _buildCompactIconAction(
                            icon: controller.showPromptCustomization.value ? Remix.arrow_up_s_line : Remix.equalizer_line,
                            tooltip: controller.showPromptCustomization.value ? AppHelper.translate('close_options') : AppHelper.translate('customize_prompt'),
                            iconColor: controller.showPromptCustomization.value ? _primarySoft : _textSecondary,
                            backgroundColor: controller.showPromptCustomization.value ? _primarySoft.withOpacity(0.10) : _cardBg,
                            borderColor: controller.showPromptCustomization.value ? _primarySoft.withOpacity(0.35) : _borderColor,
                            onTap: () => controller.showPromptCustomization.value = !controller.showPromptCustomization.value,
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [copyBtn, wordBtn, customBtn],
                      ),
                  ],
                );
              },
            ),

            if (controller.showPromptCustomization.value) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: _borderColor),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 105,
                    child: TextFormField(
                      initialValue: controller.promptDefaultMark.value,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => controller.promptDefaultMark.value = v,
                      style: TextStyle(fontSize: 11.5, color: _textPrimary),
                      decoration: _minimalInputDecoration(
                        labelText: AppHelper.translate('default_mark'),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 125,
                    child: TextFormField(
                      initialValue: controller.promptDefaultTimer.value,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => controller.promptDefaultTimer.value = v,
                      style: TextStyle(fontSize: 11.5, color: _textPrimary),
                      decoration: _minimalInputDecoration(
                        labelText: AppHelper.translate('default_timer_sec'),
                      ),
                    ),
                  ),
                  _buildToggleChip(
                    label: AppHelper.translate('auto_solve_missing_keys'),
                    selected: controller.promptAutoSolveKeys.value,
                    onTap: () => controller.promptAutoSolveKeys.value = !controller.promptAutoSolveKeys.value,
                  ),
                  _buildToggleChip(
                    label: AppHelper.translate('auto_fill_explanation'),
                    selected: controller.promptAutoExplanation.value,
                    onTap: () => controller.promptAutoExplanation.value = !controller.promptAutoExplanation.value,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller.rawQuestionsForPromptController,
                maxLines: 4,
                style: TextStyle(fontSize: 11.5, color: _textPrimary),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: _cardBg,
                  contentPadding: const EdgeInsets.all(10),
                  labelText: AppHelper.translate('optional_paste_raw_questions_label'),
                  labelStyle: TextStyle(fontSize: 11, color: _textSecondary),
                  hintText: AppHelper.translate('optional_paste_raw_questions_hint'),
                  hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!ResponsiveBuilder.isDesktop(context))
                    _buildCompactIconAction(
                      icon: controller.showPromptPreview.value ? Remix.eye_off_line : Remix.eye_line,
                      tooltip: controller.showPromptPreview.value ? AppHelper.translate('hide_prompt_content') : AppHelper.translate('view_prompt_content'),
                      iconColor: _primarySoft,
                      onTap: () => controller.showPromptPreview.value = !controller.showPromptPreview.value,
                    )
                  else
                    InkWell(
                      onTap: () => controller.showPromptPreview.value = !controller.showPromptPreview.value,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              controller.showPromptPreview.value ? Remix.eye_off_line : Remix.eye_line,
                              size: 13.5,
                              color: _primarySoft,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              controller.showPromptPreview.value ? AppHelper.translate('hide_prompt_content') : AppHelper.translate('view_prompt_content'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: _primarySoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () => controller.copyAiFormatPrompt(context, includeRawQuestions: true),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _primarySoft,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.file_copy_line, size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('copy_prompt_plus_questions'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (controller.showPromptPreview.value) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: SelectableText(
                    controller.buildAiFormatPrompt(includeRawQuestions: true),
                    style: TextStyle(fontSize: 10.5, fontFamily: 'monospace', color: _textPrimary),
                  ),
                ),
              ],
            ],
          ],
        ),
      );
    });
  }

  Widget _buildToggleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? _primarySoft.withOpacity(0.10) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? _primarySoft.withOpacity(0.45) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
              size: 13,
              color: selected ? _primarySoft : _textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? _primarySoft : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepChip(String number, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: _primarySoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: _textPrimary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: isMobile ? _cardBg : _scaffoldBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _cardBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("import_questions"),
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _textPrimary),
            ),
            Text(
              AppHelper.translate("import_questions_subtitle"),
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: _textSecondary),
            ),
          ],
        ),
        actions: [
          Obx(
            () => controller.importedQuestions.isNotEmpty
                ? IconButton(
                    icon: const Icon(Remix.delete_bin_4_line, color: _dangerSoft, size: 18),
                    tooltip: AppHelper.translate('clear_import'),
                    onPressed: () => controller.clearSelection(),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // --- SECTION 1: TOP INPUT & CONFIGURATION CARD ---
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : desktopContentPadding,
                isMobile ? 10 : 14,
                isMobile ? 14 : desktopContentPadding,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: isMobile ? EdgeInsets.zero : const EdgeInsets.all(20),
                  decoration: isMobile
                      ? null
                      : BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor),
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (user?.role == 'admin') ...[
                        Obx(
                          () => DropdownSearchFieldWidget<UserModel?>(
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
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Folder Selector
                      Text(
                        '${AppHelper.translate('group')}*',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: _textSecondary),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _showGroupSelectorDialog(context),
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            children: [
                              const Icon(Remix.folder_2_line, size: 15, color: _warningSoft),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Obx(
                                  () => Text(
                                    controller.selectedQuestionGroup.value?.title ?? AppHelper.translate('select_group'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: controller.selectedQuestionGroup.value == null ? _textSecondary : _textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              Icon(Remix.arrow_down_s_line, size: 15, color: _textSecondary),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Obx(() {
                        if (controller.importedQuestions.isNotEmpty) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Divider(height: 1, color: _borderColor),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      AppHelper.translate(
                                        "preview_imported_questions",
                                        args: [controller.importedQuestions.length.toString()],
                                      ),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (isMobile)
                                    _buildCompactIconAction(
                                      icon: Remix.refresh_line,
                                      tooltip: AppHelper.translate('reinput_questions'),
                                      iconColor: _textSecondary,
                                      backgroundColor: _scaffoldBg,
                                      onTap: controller.clearSelection,
                                    )
                                  else
                                    InkWell(
                                      onTap: controller.clearSelection,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Remix.refresh_line, size: 13, color: _textSecondary),
                                            const SizedBox(width: 5),
                                            Text(
                                              AppHelper.translate('reinput_questions'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: _textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Universal English Copy Prompt Card
                            _buildSmartPromptHelperCard(context),

                            const SizedBox(height: 18),

                            // 2. Copy-Paste CSV Array Input Section (Responsive: stack di mobile agar teks tidak tergencet!)
                            Builder(
                              builder: (ctx) {
                                final sampleBtn = InkWell(
                                  onTap: () => controller.insertSampleCsvData(ctx),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: _scaffoldBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Remix.lightbulb_line, size: 13, color: _warningSoft),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            AppHelper.translate('try_sample_questions'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: _textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );

                                final pasteBtn = InkWell(
                                  onTap: () => controller.pasteFromClipboard(ctx, autoProcess: true),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: _primarySoft.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _primarySoft.withOpacity(0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Remix.clipboard_line, size: 13, color: _primarySoft),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            AppHelper.translate('paste_and_process'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: _primarySoft,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );

                                final titleText = Text(
                                  AppHelper.translate('paste_csv_array_label'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                    color: _textPrimary,
                                  ),
                                );

                                if (isMobile) {
                                  return Row(
                                    children: [
                                      Expanded(child: titleText),
                                      const SizedBox(width: 8),
                                      _buildCompactIconAction(
                                        icon: Remix.lightbulb_line,
                                        tooltip: AppHelper.translate('try_sample_questions'),
                                        iconColor: _warningSoft,
                                        backgroundColor: _scaffoldBg,
                                        onTap: () => controller.insertSampleCsvData(ctx),
                                      ),
                                      const SizedBox(width: 6),
                                      _buildCompactIconAction(
                                        icon: Remix.clipboard_line,
                                        tooltip: AppHelper.translate('paste_and_process'),
                                        iconColor: _primarySoft,
                                        backgroundColor: _primarySoft.withOpacity(0.08),
                                        borderColor: _primarySoft.withOpacity(0.3),
                                        onTap: () => controller.pasteFromClipboard(ctx, autoProcess: true),
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: titleText),
                                    const SizedBox(width: 12),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        sampleBtn,
                                        const SizedBox(width: 6),
                                        pasteBtn,
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 8),

                            TextField(
                              controller: controller.csvTextController,
                              maxLines: 6,
                              style: TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: _textPrimary),
                              decoration: _minimalInputDecoration(
                                hintText: AppHelper.translate('csv_input_hint'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Obx(
                                  () => controller.hasCsvText.value
                                      ? TextButton(
                                          onPressed: () => controller.csvTextController.clear(),
                                          child: Text(
                                            AppHelper.translate('clear_text'),
                                            style: TextStyle(color: _textSecondary, fontSize: 11.5),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  height: 34,
                                  child: DynamicButton(
                                    onTap: () => controller.processCsvInput(context),
                                    backgroundColor: _primarySoft,
                                    borderRadius: BorderRadius.circular(8),
                                    builder: (isHovered) => Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Remix.check_double_line, size: 14, color: Colors.white),
                                        const SizedBox(width: 5),
                                        Text(
                                          AppHelper.translate("process_text"),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            Row(
                              children: [
                                Expanded(child: Divider(color: _borderColor)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    AppHelper.translate('or_upload_file_below'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: _textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider(color: _borderColor)),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // 3. Multi-Format File Upload Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
                              decoration: BoxDecoration(
                                border: Border.all(color: _borderColor),
                                borderRadius: BorderRadius.circular(12),
                                color: _scaffoldBg,
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: _successSoft.withOpacity(0.10),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Remix.file_upload_line, size: 22, color: _successSoft),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    AppHelper.translate("upload_excel_format"),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppHelper.translate("supported_import_formats_hint"),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Builder(
                                    builder: (ctx) {
                                      final dlBtn = InkWell(
                                        onTap: () => controller.downloadTemplate(ctx),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: _cardBg,
                                            border: Border.all(color: _borderColor),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Remix.download_2_line, size: 14, color: _primarySoft),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                child: Text(
                                                  AppHelper.translate("download_template"),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: _textPrimary,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );

                                      final pickBtn = InkWell(
                                        onTap: () => controller.pickExcelFile(ctx),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: _primarySoft,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Remix.folder_open_line, size: 14, color: Colors.white),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                child: Text(
                                                  AppHelper.translate("select_file"),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );

                                      if (isMobile) {
                                        return Row(
                                          children: [
                                            _buildCompactIconAction(
                                              icon: Remix.download_2_line,
                                              tooltip: AppHelper.translate('download_template'),
                                              iconColor: _primarySoft,
                                              backgroundColor: _cardBg,
                                              onTap: () => controller.downloadTemplate(ctx),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(child: pickBtn),
                                          ],
                                        );
                                      }
                                      return Wrap(
                                        spacing: 10,
                                        runSpacing: 10,
                                        alignment: WrapAlignment.center,
                                        children: [dlBtn, pickBtn],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),

                      Obx(() {
                        if (controller.errorMessage.value.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Text(
                            controller.errorMessage.value,
                            style: const TextStyle(
                              color: _dangerSoft,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),

            // --- SECTION 2: LAZY SLIVER LIST FOR IMPORTED QUESTIONS ---
            Obx(() {
              final questions = controller.importedQuestions;
              if (questions.isEmpty) {
                return const SliverToBoxAdapter(child: SizedBox(height: 28));
              }

              return SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 14 : desktopContentPadding,
                  12,
                  isMobile ? 14 : desktopContentPadding,
                  0,
                ),
                sliver: SliverList.builder(
                  itemCount: questions.length,
                  itemBuilder: (ctx, index) {
                    final q = questions[index];
                    return RepaintBoundary(
                      child: _ImportedQuestionCard(
                        key: ValueKey(q.id ?? index),
                        question: q,
                        index: index,
                        controller: controller,
                        cardBg: _cardBg,
                        scaffoldBg: _scaffoldBg,
                        borderColor: _borderColor,
                        textPrimary: _textPrimary,
                        textSecondary: _textSecondary,
                        inputDecorationBuilder: (label) => _minimalInputDecoration(labelText: label),
                      ),
                    );
                  },
                ),
              );
            }),

            // --- SECTION 3: SAVE FOOTER ---
            Obx(() {
              if (controller.importedQuestions.isEmpty) {
                return const SliverToBoxAdapter(child: SizedBox.shrink());
              }
              return SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 14 : desktopContentPadding,
                  6,
                  isMobile ? 14 : desktopContentPadding,
                  36,
                ),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: SizedBox(
                      height: 36,
                      child: DynamicButton(
                        onTap: controller.isSaving.value ? null : () => controller.saveQuestions(context),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(9),
                        builder: (isHovered) => controller.isSaving.value
                            ? const SizedBox(height: 18, width: 18, child: LoadingAnimationWidget())
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  AppHelper.translate("confirm_and_save"),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      }),
    );
  }
}

// ============================================================================
// LAZY STATELESS IMPORTED QUESTION CARD & GFM TABLE + LATEX RENDERER
// ============================================================================

class _ImportedQuestionCard extends StatelessWidget {
  final QuestionModel question;
  final int index;
  final QuestionImportController controller;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final InputDecoration Function(String label) inputDecorationBuilder;

  static const Color _primarySoft = Color(0xFF4F46E5);
  static const Color _successSoft = Color(0xFF10B981);
  static const Color _dangerSoft = Color(0xFFF43F5E);
  static const Color _orangeSoft = Color(0xFFF97316);

  const _ImportedQuestionCard({
    super.key,
    required this.question,
    required this.index,
    required this.controller,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.inputDecorationBuilder,
  });

  @override
  Widget build(BuildContext context) {
    String rawText = AppHelper.translate("content_error");
    if (question.questionContent != null && question.questionContent!.isNotEmpty) {
      rawText = question.questionContent!.first['data'] as String;
    }

    final isMultiple = question.questionType == QuestionType.mcqMultipleAnswer;
    final Color typeColor = isMultiple ? _orangeSoft : (question.questionType == QuestionType.subjective ? _successSoft : _primarySoft);

    return Obx(() {
      final isEditingContent = controller.editingContentIndex.value == index;
      final isEditingExplanation = controller.editingExplanationIndex.value == index;

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: (isEditingContent || isEditingExplanation) ? _primarySoft.withOpacity(0.55) : borderColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '#${index + 1}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _primarySoft,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: typeColor.withOpacity(0.25)),
                  ),
                  child: Text(
                    QuestionModel.questionTypeText(question.questionType) ?? AppHelper.translate('unknown'),
                    style: TextStyle(
                      fontSize: 10,
                      color: typeColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (isMultiple) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: _orangeSoft.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      AppHelper.translate(
                        'answers_selected_count',
                        args: [(question.mcqAnswers?.length ?? 0).toString()],
                      ),
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: _orangeSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  AppHelper.translate(
                    "mark_timer_format",
                    args: [question.mark.toString(), question.timer.toString()],
                  ),
                  style: TextStyle(fontSize: 10.5, color: textSecondary),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Remix.delete_bin_4_line, size: 15, color: _dangerSoft),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(5),
                  tooltip: AppHelper.translate('delete_question'),
                  onPressed: () => controller.removeImportedQuestion(index),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // --- 1. QUESTION CONTENT ---
            if (isEditingContent && controller.activeQuillController != null)
              Container(
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(9),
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
                    Divider(height: 1, color: borderColor),
                    Container(
                      height: 160,
                      padding: const EdgeInsets.all(10),
                      child: quill.QuillEditor(
                        controller: controller.activeQuillController!,
                        focusNode: controller.quillFocusNode,
                        scrollController: controller.quillScrollController,
                        config: quill.QuillEditorConfig(
                          autoFocus: true,
                          padding: EdgeInsets.zero,
                          customStyles: quill.DefaultStyles(
                            paragraph: quill.DefaultTextBlockStyle(
                              TextStyle(fontSize: 12.5, color: textPrimary),
                              const quill.HorizontalSpacing(0, 0),
                              const quill.VerticalSpacing(6, 0),
                              const quill.VerticalSpacing(0, 0),
                              null,
                            ),
                          ),
                          maxHeight: 220,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(9)),
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: controller.cancelEditingContent,
                            child: Text(
                              AppHelper.translate("cancel"),
                              style: TextStyle(fontSize: 11.5, color: textSecondary),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton(
                            onPressed: controller.saveEditingContent,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primarySoft,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              AppHelper.translate("save_changes"),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                            ),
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
                    child: _FastImportMarkdownMathText(
                      data: rawText,
                      isQuestionStem: true,
                      textStyle: TextStyle(
                        fontWeight: FontWeight.w400,
                        fontSize: 12.5,
                        height: 1.5,
                        color: textPrimary,
                      ),
                      borderColor: borderColor,
                      cardBg: cardBg,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Remix.edit_box_line, color: _primarySoft, size: 15.5),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(5),
                    tooltip: AppHelper.translate('edit_question_content'),
                    onPressed: () => controller.startEditingContent(index),
                  ),
                ],
              ),

            const SizedBox(height: 10),

            // --- MCQ OPTIONS ---
            if (question.mcqOptions != null && question.mcqOptions!.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: question.mcqOptions!.map((opt) {
                  final bool isCorrect = question.mcqAnswers?.contains(opt.id) ?? false;

                  return InkWell(
                    onTap: () => controller.toggleMcqAnswer(index, opt.id!),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: isCorrect ? _successSoft.withOpacity(0.08) : scaffoldBg,
                        border: Border.all(
                          color: isCorrect ? _successSoft.withOpacity(0.45) : borderColor,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isMultiple ? (isCorrect ? Remix.checkbox_fill : Remix.checkbox_blank_line) : (isCorrect ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line),
                            color: isCorrect ? _successSoft : textSecondary,
                            size: 15.5,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FastImportMarkdownMathText(
                              data: opt.text ?? '',
                              isOption: true,
                              textStyle: TextStyle(
                                color: textPrimary,
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: isCorrect ? FontWeight.w500 : FontWeight.w400,
                              ),
                              borderColor: borderColor,
                              cardBg: cardBg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

            if (question.questionType == QuestionType.subjective && (question.subjectivePossibleAnswers?.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${AppHelper.translate("possible_answers")}: ${question.subjectivePossibleAnswers!.join(', ')}',
                  style: const TextStyle(
                    color: _successSoft,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

            // --- 2. EXPLANATION ---
            const SizedBox(height: 8),
            if (isEditingExplanation)
              Container(
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextField(
                        controller: controller.editExplanationController,
                        maxLines: 3,
                        style: TextStyle(fontSize: 12, color: textPrimary),
                        decoration: inputDecorationBuilder(
                          AppHelper.translate('explanation_markdown_latex'),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: controller.cancelEditingExplanation,
                            child: Text(
                              AppHelper.translate("cancel"),
                              style: TextStyle(fontSize: 11.5, color: textSecondary),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton(
                            onPressed: controller.saveEditingExplanation,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primarySoft,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              AppHelper.translate("save_changes"),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (question.explanation != null && question.explanation!.trim().isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _FastImportMarkdownMathText(
                        data: question.explanation!,
                        textStyle: TextStyle(fontSize: 11.5, height: 1.4, color: textSecondary),
                        borderColor: borderColor,
                        cardBg: cardBg,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.edit_box_line, color: _primarySoft, size: 15),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => controller.startEditingExplanation(index),
                    ),
                  ],
                ),
              )
            else
              InkWell(
                onTap: () => controller.startEditingExplanation(index),
                borderRadius: BorderRadius.circular(7),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.add_line, size: 13.5, color: _primarySoft),
                      const SizedBox(width: 4),
                      Text(
                        AppHelper.translate("add_explanation"),
                        style: const TextStyle(
                          color: _primarySoft,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _FastImportMarkdownMathText extends StatelessWidget {
  final String data;
  final TextStyle textStyle;
  final Color borderColor;
  final Color cardBg;
  final bool isQuestionStem;
  final bool isOption;

  static final md.ExtensionSet _gfmLatexExtensionSet = md.ExtensionSet(
    [
      ...md.ExtensionSet.gitHubFlavored.blockSyntaxes,
      LatexBlockSyntax(),
    ],
    [
      ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
      LatexInlineSyntax(),
    ],
  );

  static final RegExp _richSyntaxCheck = RegExp(r'[\$\\\*_\#`\[\]\<\>\|]');

  const _FastImportMarkdownMathText({
    required this.data,
    required this.textStyle,
    required this.borderColor,
    required this.cardBg,
    this.isQuestionStem = false,
    this.isOption = false,
  });

  @override
  Widget build(BuildContext context) {
    final sanitized = QuillHelper.sanitizeMarkdownAndLatex(
      data.trim(),
      isQuestionStem: isQuestionStem,
      isOption: isOption,
    );
    if (sanitized.isEmpty) return const SizedBox.shrink();

    if (!_richSyntaxCheck.hasMatch(sanitized)) {
      return Text(sanitized, style: textStyle);
    }

    final double baseSize = textStyle.fontSize ?? 12.5;
    return MarkdownBody(
      data: sanitized,
      fitContent: false,
      styleSheet: MarkdownStyleSheet(
        p: textStyle,
        pPadding: const EdgeInsets.only(bottom: 6),
        strong: textStyle.copyWith(fontWeight: FontWeight.w600),
        tableHead: textStyle.copyWith(fontSize: baseSize - 0.5, fontWeight: FontWeight.w600),
        tableBody: textStyle.copyWith(fontSize: baseSize - 0.5, height: 1.45),
        tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        tableBorder: TableBorder.all(
          color: borderColor,
          width: 1,
          borderRadius: BorderRadius.circular(8),
        ),
        tableCellsDecoration: BoxDecoration(color: cardBg),
      ),
      builders: {'latex': LatexElementBuilder()},
      extensionSet: _gfmLatexExtensionSet,
    );
  }
}
