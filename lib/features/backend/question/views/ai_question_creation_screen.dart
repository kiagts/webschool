import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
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

  // --- MODERN MINIMALIST PALETTE (Aligned with QuestionListScreen) ---
  static const Color _primarySoft = Color(0xFF4F46E5); // Indigo
  static const Color _successSoft = Color(0xFF10B981); // Emerald
  static const Color _dangerSoft = Color(0xFFF43F5E); // Rose
  static const Color _warningSoft = Color(0xFFF59E0B); // Amber
  static const Color _infoSoft = Color(0xFF3B82F6); // Blue

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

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

  Widget _buildModeSwitcher() {
    return Obx(() {
      final isDocMode = controller.creationMode.value == 'document';
      return Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => controller.setCreationMode('topic'),
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: !isDocMode ? _primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Remix.sparkling_2_line,
                        size: 14,
                        color: !isDocMode ? Colors.white : _textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          AppHelper.translate('create_from_topic_prompt'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: !isDocMode ? FontWeight.w600 : FontWeight.w400,
                            color: !isDocMode ? Colors.white : _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: () => controller.setCreationMode('document'),
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDocMode ? _primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Remix.file_word_2_line,
                        size: 14,
                        color: isDocMode ? Colors.white : _textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          AppHelper.translate('upload_word_or_pdf'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isDocMode ? FontWeight.w600 : FontWeight.w400,
                            color: isDocMode ? Colors.white : _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildDocumentUploadSection(BuildContext context) {
    return Obx(() {
      final doc = controller.uploadedDocument.value;
      final isParsing = controller.isParsingDocument.value;

      if (isParsing) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            children: [
              const SizedBox(width: 24, height: 24, child: LoadingAnimationWidget()),
              const SizedBox(height: 10),
              Text(
                AppHelper.translate('reading_doc_detecting_format'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w400,
                  color: _textSecondary,
                ),
              ),
            ],
          ),
        );
      }

      if (doc == null) {
        return InkWell(
          onTap: () => controller.pickDocumentFile(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Remix.upload_cloud_2_line, size: 22, color: _primarySoft),
                ),
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate('select_word_or_pdf_file'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate('smart_detect_doc_description'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: _textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      final ext = (doc.extension ?? '').toLowerCase();
      final isPdf = ext == 'pdf';

      return Container(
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
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (isPdf ? _dangerSoft : _infoSoft).withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isPdf ? Remix.ri_file_pdf_2_line : Remix.file_word_2_line,
                    color: isPdf ? _dangerSoft : _infoSoft,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        doc.lengthSync() != null ? '${(doc.lengthSync()! / 1024).toStringAsFixed(1)} KB • ${controller.detectedFormatSummary.value}' : controller.detectedFormatSummary.value,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: AppHelper.translate('change_file'),
                  onPressed: () => controller.pickDocumentFile(context),
                  icon: const Icon(Remix.refresh_line, size: 16, color: _primarySoft),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(6),
                ),
                IconButton(
                  tooltip: AppHelper.translate('remove_file'),
                  onPressed: controller.clearUploadedDocument,
                  icon: const Icon(Remix.delete_bin_line, size: 16, color: _dangerSoft),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(6),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (controller.detectedHasOptions.value)
                  _buildSmallBadge(
                    icon: Remix.list_check_2,
                    label: AppHelper.translate('options_a_e'),
                    color: _successSoft,
                  ),
                if (controller.detectedHasStatements.value)
                  _buildSmallBadge(
                    icon: Remix.list_ordered,
                    label: AppHelper.translate('numbered_statements'),
                    color: _infoSoft,
                  ),
                if (controller.detectedHasAnswerKey.value)
                  _buildSmallBadge(
                    icon: Remix.key_2_line,
                    label: AppHelper.translate('answer_key'),
                    color: _warningSoft,
                  ),
                if (controller.detectedHasMath.value)
                  _buildSmallBadge(
                    icon: Remix.functions,
                    label: AppHelper.translate('math_latex_formula'),
                    color: _primarySoft,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('document_processing_mode'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildProcessModeCard(
                    selected: controller.documentProcessMode.value == 'extract',
                    icon: Remix.file_search_line,
                    title: AppHelper.translate('extract_and_format_questions'),
                    subtitle: AppHelper.translate('extract_and_format_subtitle'),
                    onTap: () => controller.setDocumentProcessMode('extract'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildProcessModeCard(
                    selected: controller.documentProcessMode.value == 'generate_from_material',
                    icon: Remix.sparkling_2_line,
                    title: AppHelper.translate('create_new_questions_from_material'),
                    subtitle: AppHelper.translate('create_new_from_material_subtitle'),
                    onTap: () => controller.setDocumentProcessMode('generate_from_material'),
                  ),
                ),
              ],
            ),
            if (controller.documentProcessMode.value == 'extract') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => controller.autoCompleteMissingAnswersWithAi.value = !controller.autoCompleteMissingAnswersWithAi.value,
                      borderRadius: BorderRadius.circular(6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: Checkbox(
                              visualDensity: VisualDensity.compact,
                              activeColor: _primarySoft,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                              value: controller.autoCompleteMissingAnswersWithAi.value,
                              onChanged: (val) => controller.autoCompleteMissingAnswersWithAi.value = val ?? true,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              AppHelper.translate('auto_complete_missing_answers_ai'),
                              style: TextStyle(fontSize: 11, color: _textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            InkWell(
              onTap: () => controller.showExtractedPreview.value = !controller.showExtractedPreview.value,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      controller.showExtractedPreview.value ? Remix.eye_off_line : Remix.eye_line,
                      size: 13.5,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      controller.showExtractedPreview.value ? AppHelper.translate('hide_document_extracted_text') : AppHelper.translate('view_edit_document_extracted_text'),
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
            if (controller.showExtractedPreview.value) ...[
              const SizedBox(height: 6),
              TextFormField(
                initialValue: controller.extractedDocumentText.value,
                maxLines: 6,
                onChanged: (val) {
                  controller.extractedDocumentText.value = val;
                  controller.analyzeDocumentStructure(val, doc.name);
                },
                style: TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: _textPrimary),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: _cardBg,
                  contentPadding: const EdgeInsets.all(10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  helperText: AppHelper.translate('editable_extracted_text_helper'),
                  helperStyle: TextStyle(fontSize: 10, color: _textSecondary),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildSmallBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: _textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessModeCard({
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? _primarySoft.withOpacity(0.08) : _cardBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? _primarySoft.withOpacity(0.45) : _borderColor,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: selected ? _primarySoft : _textSecondary),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? _primarySoft : _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10,
                color: _textSecondary,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: _textSecondary,
        ),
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

  @override
  Widget build(BuildContext context) {
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _cardBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('ai_creation_questions'),
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _textPrimary),
            ),
            Text(
              AppHelper.translate('ai_creation_subtitle'),
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: _textSecondary),
            ),
          ],
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // --- SECTION 1: CONFIGURATION CARD ---
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : desktopContentPadding,
                14,
                isMobile ? 14 : desktopContentPadding,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: EdgeInsets.all(isMobile ? 14 : 20),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildModeSwitcher(),
                      const SizedBox(height: 16),

                      Obx(() {
                        final isDocMode = controller.creationMode.value == 'document';
                        if (!isDocMode) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _buildDocumentUploadSection(context),
                        );
                      }),

                      Obx(() {
                        final isDocMode = controller.creationMode.value == 'document';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildMinimalLabel(
                              isDocMode ? AppHelper.translate('additional_instruction_optional') : AppHelper.translate('prompt'),
                            ),
                            TextField(
                              controller: controller.topicController,
                              maxLines: isDocMode ? 2 : 3,
                              style: TextStyle(fontSize: 12, color: _textPrimary),
                              decoration: _minimalInputDecoration(
                                hintText: isDocMode ? AppHelper.translate('doc_prompt_hint') : AppHelper.translate('enter_your_prompt').toSentenceCase(),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Remix.translate_2, size: 12.5, color: _primarySoft),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    AppHelper.translate('auto_language_bilingual_hint'),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: _textSecondary,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }),
                      const SizedBox(height: 16),

                      // Slider (Isolated Obx so dragging only rebuilds the slider)
                      Obx(() {
                        final bool isDocExtractMode = controller.creationMode.value == 'document' && controller.documentProcessMode.value == 'extract';
                        if (isDocExtractMode) return const SizedBox.shrink();

                        final int currentCount = controller.numQuestions.value.clamp(1, 30);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${AppHelper.translate('number_of_questions')} ($currentCount)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: _textSecondary,
                                  ),
                                ),
                                Wrap(
                                  spacing: 5,
                                  children: [5, 10, 15, 20, 30].map((preset) {
                                    final selected = currentCount == preset;
                                    return InkWell(
                                      onTap: () => controller.numQuestions.value = preset,
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: selected ? _primarySoft : _scaffoldBg,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: selected ? _primarySoft : _borderColor,
                                          ),
                                        ),
                                        child: Text(
                                          '$preset',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                            color: selected ? Colors.white : _textSecondary,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                              ),
                              child: Slider(
                                value: currentCount.toDouble(),
                                thumbColor: _primarySoft,
                                activeColor: _primarySoft,
                                inactiveColor: _borderColor,
                                min: 1,
                                max: 30,
                                divisions: 29,
                                onChanged: (value) => controller.numQuestions.value = value.round(),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        );
                      }),

                      if (user?.role == 'admin') ...[
                        Obx(
                          () => DropdownSearchFieldWidget<UserModel?>(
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
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Clean Folder Selector (No Rigid Language Selector)
                      _buildMinimalLabel('${AppHelper.translate('group')}*'),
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

                      // Question Types (Isolated Obx)
                      Obx(() {
                        final bool isDocExtractMode = controller.creationMode.value == 'document' && controller.documentProcessMode.value == 'extract';
                        if (isDocExtractMode) return const SizedBox.shrink();

                        final selectedTypes = controller.selectedQuestionTypes.toList();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 16),
                            _buildMinimalLabel(AppHelper.translate('question_types')),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: QuestionType.values.where((type) => type != QuestionType.crossWord).map((type) {
                                final selected = selectedTypes.contains(type);
                                return InkWell(
                                  onTap: () => controller.toggleQuestionType(type),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: selected ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: selected ? _primarySoft.withOpacity(0.45) : _borderColor,
                                      ),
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
                                          QuestionModel.questionTypeText(type) ?? '',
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
                              }).toList(),
                            ),
                          ],
                        );
                      }),

                      const SizedBox(height: 18),
                      Obx(() {
                        final bool isDocExtractMode = controller.creationMode.value == 'document' && controller.documentProcessMode.value == 'extract';
                        final bool generating = controller.isGenerating.value;

                        return SizedBox(
                          height: 36,
                          child: DynamicButton(
                            onTap: generating ? null : () => controller.generateQuestions(context),
                            backgroundColor: _primarySoft,
                            hoverColor: _primarySoft.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(9),
                            builder: (isHovered) => generating && controller.generatedQuestions.isEmpty
                                ? const SizedBox(width: 18, height: 18, child: LoadingAnimationWidget())
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isDocExtractMode ? Remix.flashlight_line : Remix.sparkling_2_line,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isDocExtractMode ? AppHelper.translate('detect_and_format_questions') : AppHelper.translate('generate_questions'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        );
                      }),

                      // Progress Banner (Isolated Obx)
                      Obx(() {
                        if (!controller.isGenerating.value) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _scaffoldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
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
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: _primarySoft,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${controller.progress.value} / ${controller.totalTargetQuestions.value}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    minHeight: 5,
                                    backgroundColor: _borderColor,
                                    valueColor: const AlwaysStoppedAnimation<Color>(_primarySoft),
                                    value: controller.progress.value > 0 && controller.totalTargetQuestions.value > 0 ? (controller.progress.value / controller.totalTargetQuestions.value).clamp(0.0, 1.0) : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                      Obx(() {
                        if (controller.errorMessage.value.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            controller.errorMessage.value,
                            style: const TextStyle(fontSize: 11.5, color: _dangerSoft),
                          ),
                        );
                      }),

                      // Header for Generated Questions
                      Obx(() {
                        if (controller.generatedQuestions.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 22),
                            Divider(height: 1, color: _borderColor),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${AppHelper.translate('generated_questions')} (${controller.generatedQuestions.length})',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => controller.copyGeneratedQuestionsAsCsvArray(context),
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
                                        const Icon(Remix.file_copy_line, size: 13.5, color: _primarySoft),
                                        const SizedBox(width: 5),
                                        Text(
                                          AppHelper.translate('copy_as_csv_array'),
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
                      }),
                    ],
                  ),
                ),
              ),
            ),

            // --- SECTION 2: LAZY SLIVER LIST FOR GENERATED QUESTIONS ---
            Obx(() {
              final questions = controller.generatedQuestions;
              if (questions.isEmpty) {
                return const SliverToBoxAdapter(child: SizedBox(height: 24));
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
                    final question = questions[index];
                    return RepaintBoundary(
                      child: _AiGeneratedQuestionCard(
                        key: ValueKey(question.id ?? index),
                        question: question,
                        index: index,
                        controller: controller,
                        cardBg: _cardBg,
                        scaffoldBg: _scaffoldBg,
                        borderColor: _borderColor,
                        textPrimary: _textPrimary,
                        textSecondary: _textSecondary,
                        inputDecorationBuilder: (label) => _minimalInputDecoration(labelText: label),
                        badgeBuilder: (icon, label, color) => _buildSmallBadge(
                          icon: icon,
                          label: label,
                          color: color,
                        ),
                      ),
                    );
                  },
                ),
              );
            }),

            // --- SECTION 3: SAVE FOOTER ---
            Obx(() {
              if (controller.generatedQuestions.isEmpty || controller.isGenerating.value) {
                return const SliverToBoxAdapter(child: SizedBox(height: 32));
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
                        hoverColor: _primarySoft.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(9),
                        builder: (isHovered) => controller.isSaving.value
                            ? const SizedBox(width: 18, height: 18, child: LoadingAnimationWidget())
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14.0),
                                child: Text(
                                  AppHelper.translate('save_questions'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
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
// LAZY STATELESS QUESTION CARD & GFM TABLE + LATEX RENDERER
// ============================================================================

class _AiGeneratedQuestionCard extends StatelessWidget {
  final QuestionModel question;
  final int index;
  final AiQuestionCreationController controller;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final InputDecoration Function(String label) inputDecorationBuilder;
  final Widget Function(IconData icon, String label, Color color) badgeBuilder;

  static const Color _primarySoft = Color(0xFF4F46E5);
  static const Color _successSoft = Color(0xFF10B981);
  static const Color _dangerSoft = Color(0xFFF43F5E);
  static const Color _warningSoft = Color(0xFFF59E0B);

  const _AiGeneratedQuestionCard({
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
    required this.badgeBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final contentData = (question.questionContent != null && question.questionContent!.isNotEmpty) ? question.questionContent!.first['data']?.toString() : null;
    final displayContent = (contentData != null && contentData.isNotEmpty) ? contentData : AppHelper.translate('generating');

    return Obx(() {
      final isCardGenerating = controller.questionGeneratingStatus[question.id]?.value == true;
      final isEditing = controller.editingQuestionIds.contains(question.id);

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isEditing ? _primarySoft.withOpacity(0.55) : (isCardGenerating ? _primarySoft.withOpacity(0.3) : borderColor),
              width: 1,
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
                  Expanded(
                    child: Text(
                      isCardGenerating ? AppHelper.translate('generating') : (QuestionModel.questionTypeText(question.questionType) ?? ''),
                      style: TextStyle(
                        fontSize: 11,
                        color: textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  if (isCardGenerating) const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget()),
                  if (!isCardGenerating) ...[
                    IconButton(
                      icon: Icon(
                        isEditing ? Remix.check_line : Remix.edit_box_line,
                        size: 16,
                      ),
                      color: isEditing ? _successSoft : _primarySoft,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(5),
                      tooltip: isEditing ? AppHelper.translate("save_changes") : AppHelper.translate("edit_question"),
                      onPressed: () => controller.toggleEditMode(question.id!),
                    ),
                    IconButton(
                      icon: const Icon(Remix.delete_bin_4_line, size: 15.5),
                      color: _dangerSoft,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(5),
                      tooltip: AppHelper.translate('delete_question'),
                      onPressed: () => controller.removeQuestion(question.id!),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              if (isEditing)
                TextField(
                  controller: controller.contentControllers[question.id],
                  maxLines: null,
                  style: TextStyle(fontSize: 12, color: textPrimary),
                  decoration: inputDecorationBuilder(
                    AppHelper.translate('question_content_markdown_latex'),
                  ),
                )
              else
                _FastMarkdownMathText(
                  data: displayContent,
                  isQuestionStem: true,
                  textStyle: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: isCardGenerating ? textSecondary : textPrimary,
                  ),
                  borderColor: borderColor,
                  cardBg: cardBg,
                ),

              if (!isCardGenerating && (question.mcqOptions?.isNotEmpty ?? false)) ...[
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate('options'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                ...question.mcqOptions!.asMap().entries.map((entry) {
                  final int optIndex = entry.key;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Container(
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Obx(() {
                            final bestList = controller.mcqBestAnswers[question.id];
                            final isChecked = bestList != null && bestList.contains(entry.value.id);
                            return SizedBox(
                              width: 30,
                              height: 30,
                              child: Checkbox(
                                activeColor: _successSoft,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                value: isChecked,
                                onChanged: (value) {
                                  if (value == null) return;
                                  controller.updateMcqBestAnswer(
                                    question.id!,
                                    entry.value.id!,
                                    value,
                                  );
                                },
                              ),
                            );
                          }),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6.0,
                                horizontal: 4.0,
                              ),
                              child: isEditing
                                  ? TextField(
                                      controller: controller.optionControllers[question.id]![optIndex],
                                      maxLines: null,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        hintText: AppHelper.translate('option_text_hint'),
                                      ),
                                      style: TextStyle(fontSize: 12, color: textPrimary),
                                    )
                                  : _FastMarkdownMathText(
                                      data: entry.value.text ?? '',
                                      isOption: true,
                                      textStyle: TextStyle(fontSize: 12, color: textPrimary),
                                      borderColor: borderColor,
                                      cardBg: cardBg,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],

              if (!isCardGenerating && (question.subjectivePossibleAnswers?.isNotEmpty ?? false)) ...[
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate('possible_answers'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: question.subjectivePossibleAnswers!
                      .map(
                        (answer) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            answer,
                            style: const TextStyle(fontSize: 11, color: _primarySoft),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],

              const SizedBox(height: 10),

              if (isEditing)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 75,
                      child: TextField(
                        controller: controller.markControllers[question.id]!,
                        decoration: inputDecorationBuilder(AppHelper.translate('mark')),
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: TextStyle(fontSize: 12, color: textPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 85,
                      child: TextField(
                        controller: controller.timerControllers[question.id],
                        decoration: inputDecorationBuilder(AppHelper.translate('timer_seconds_short')),
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: TextStyle(fontSize: 12, color: textPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: controller.explanationControllers[question.id]!,
                        maxLines: null,
                        decoration: inputDecorationBuilder(AppHelper.translate('explanation_markdown_latex')),
                        style: TextStyle(fontSize: 12, color: textPrimary),
                      ),
                    ),
                  ],
                )
              else if (!isCardGenerating)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        badgeBuilder(
                          Remix.medal_line,
                          '${question.mark ?? 1} ${AppHelper.translate("pts_short")}',
                          _warningSoft,
                        ),
                        const SizedBox(width: 6),
                        badgeBuilder(
                          Remix.time_line,
                          AppHelper.translate(
                            'seconds_short',
                            args: [(question.timer ?? defaultQuestionTimer).toString()],
                          ),
                          _primarySoft,
                        ),
                      ],
                    ),
                    if (question.explanation != null && question.explanation!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: _FastMarkdownMathText(
                          data: question.explanation!,
                          textStyle: TextStyle(fontSize: 11.5, color: textSecondary),
                          borderColor: borderColor,
                          cardBg: cardBg,
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _FastMarkdownMathText extends StatelessWidget {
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

  const _FastMarkdownMathText({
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
