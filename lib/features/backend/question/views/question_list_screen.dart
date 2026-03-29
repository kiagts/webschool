import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

// --- TAMBAHAN IMPORT UNTUK MARKDOWN & LATEX ---
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:flutter_math_fork/flutter_math.dart';
// ----------------------------------------------

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/views/question_group_screen.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/question_group_dialog.dart';
import '../controllers/question_list_controller.dart';
import 'ai_question_creation_screen.dart';
import 'question_form_screen.dart';
import 'question_import_screen.dart';

class QuestionListScreen extends StatefulWidget {
  const QuestionListScreen({super.key});

  @override
  State<QuestionListScreen> createState() => _QuestionListScreenState();
}

class _QuestionListScreenState extends State<QuestionListScreen> {
  late QuestionListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<QuestionListController>(tag: 'list')) {
      controller = Get.find<QuestionListController>(tag: 'list');
    } else {
      controller = Get.put(QuestionListController(context: context), tag: 'list');
    }
    _searchTextController = TextEditingController();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuestionListController>(tag: 'list')) {
        Get.delete<QuestionListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  void _showQuestionGroupFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
          title: Text(
            AppHelper.translate('question_group').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: QuestionGroupDialog(
              authorId: user?.role == 'admin' ? null : user?.id,
              onGroupSelected: (group) {
                controller.selectedQuestionGroup.value = group;
                controller.refreshData();
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        groupDropDown(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: searchWidget(),
                ),
              ),
              topMenu(isMobile: true),
            ],
          ),
        ),
        Obx(
          () => controller.isLoading.value && controller.displayItems.isEmpty
              ? const SizedBox(height: 160, child: LoadingAnimationWidget())
              : controller.selectedQuestionGroup.value == null
              ? SizedBox(
                  height: 250,
                  child: Center(
                    child: Text(
                      AppHelper.translate('please_select_group').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(kSpacing),
                  child: listItems(),
                ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: groupDropDown(),
        ),
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        Expanded(
          child: Obx(
            () => controller.isLoading.value && controller.displayItems.isEmpty
                ? const LoadingAnimationWidget()
                : controller.selectedQuestionGroup.value == null
                ? Center(
                    child: Text(
                      AppHelper.translate('please_select_group').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(kSpacing),
                    child: listItems(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget groupDropDown() {
    return Obx(
      () => TextButton.icon(
        onPressed: _showQuestionGroupFilterDialog,
        iconAlignment: IconAlignment.end,
        icon: Icon(Icons.arrow_drop_down, color: Theme.of(context).colorScheme.onSurface),
        label: Text(
          controller.selectedQuestionGroup.value == null ? AppHelper.translate('select_group').toTitleCase() : controller.selectedQuestionGroup.value!.title ?? '',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            controller.searchQuery.value = '';
            _debounceTimer?.cancel();
            controller.updateDisplayItems();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: isMobile ? 8 : kSpacing,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // --- BULK DELETE BUTTON ---
        Obx(() {
          if (controller.selectedQuestions.isNotEmpty) {
            return DynamicButton(
              onTap: () => controller.deleteBulk(),
              backgroundColor: Colors.red.shade600,
              hoverColor: Colors.red.shade800,
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 18),
                  if (!isMobile) ...[
                    const SizedBox(width: 6),
                    Text(
                      'Delete (${controller.selectedQuestions.length})',
                      style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            );
          }
          return const SizedBox.shrink();
        }),

        // Select All Button
        Obx(() {
          if (controller.displayItems.isNotEmpty) {
            bool allSelected = controller.selectedQuestions.length == controller.displayItems.length;
            return InkWell(
              onTap: controller.toggleSelectAll,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: allSelected ? primary.withOpacity(0.1) : Colors.transparent,
                  border: Border.all(color: allSelected ? primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(allSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line, size: 20, color: allSelected ? primary : Colors.grey.shade400),
              ),
            );
          }
          return const SizedBox.shrink();
        }),

        DynamicButton(
          onTap: () => AppRoutes.pushGlobalScreen(child: const QuestionGroupScreen()),
          backgroundColor: Colors.blueGrey,
          hoverColor: Colors.blueGrey.withOpacity(0.8),
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.gridOutline, color: Colors.white, size: 20),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('manage_groups').toTitleCase(),
                    style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            );
          },
        ),

        // Create Menu
        PopupMenuButton<int>(
          tooltip: AppHelper.translate('add_new'),
          offset: const Offset(0, 45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          color: Theme.of(context).cardColor,
          elevation: 4,
          onSelected: (value) async {
            dynamic result;
            if (value == 1) {
              result = await AppRoutes.pushGlobalScreen(child: const QuestionFormScreen());
            } else if (value == 2) {
              result = await AppRoutes.pushGlobalScreen(child: const QuestionImportScreen());
            } else if (value == 3) {
              result = await AppRoutes.pushGlobalScreen(child: const AiQuestionCreationScreen());
            }
            if (result != null) await controller.refreshData();
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 1,
              child: Row(
                children: [
                  Icon(EvaIcons.editOutline, color: primary, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 2,
              child: Row(
                children: [
                  const Icon(EvaIcons.uploadOutline, color: Colors.teal, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('import_excel').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 3,
              child: Row(
                children: [
                  const Icon(EvaIcons.bulbOutline, color: Colors.blueAccent, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('create_with_ai').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(kBorderRadius),
              boxShadow: [
                BoxShadow(
                  color: primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.plus, color: Colors.white, size: 20),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    'Create',
                    style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget listItems() => Obx(
    () => Column(
      children: [
        StaggeredGrid.count(
          crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
          mainAxisSpacing: kSpacing,
          crossAxisSpacing: kSpacing,
          children: List.generate(
            controller.displayItems.length,
            (index) {
              final item = controller.displayItems[index];
              final group = controller.selectedQuestionGroup.value;
              final teacher = controller.teachers.firstWhereOrNull((element) => element.id == item.authorId);
              final isSelected = controller.selectedQuestions.contains(item.id);

              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.02) : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    // BORDER SAMAR & CLEAN
                    color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.15),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02), // SHADOW SANGAT LEMBUT
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(kSpacing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- HEADER: Checkbox, Index, Type, and Options Menu ---
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Checkbox(
                          value: isSelected,
                          onChanged: (val) => controller.toggleSelection(item.id),
                          activeColor: Theme.of(context).colorScheme.primary,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        ),
                        const SizedBox(width: 4),

                        // Soft Colorful Index
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Soft Colorful Type Label
                        Expanded(
                          child: Container(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                QuestionModel.questionTypeText(item.questionType) ?? '',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // --- COMPACT MORE OPTIONS MENU ---
                        PopupMenuButton<int>(
                          icon: Icon(Remix.more_2_fill, color: Colors.grey.shade500, size: 20),
                          tooltip: 'Question Options',
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 3,
                          onSelected: (value) {
                            if (value == 1) controller.edit(item);
                            if (value == 2) controller.delete(item);
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 1,
                              child: Row(
                                children: [
                                  Icon(Remix.edit_box_line, size: 18, color: Theme.of(context).primaryColor),
                                  const SizedBox(width: 10),
                                  const Text('Edit Question', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 2,
                              child: Row(
                                children: [
                                  Icon(Remix.delete_bin_4_line, size: 18, color: Colors.red.shade400),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Delete',
                                    style: TextStyle(fontSize: 13, color: Colors.red.shade500, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Question Content
                    ViewQuestionContent(question: item),
                    const SizedBox(height: 12),

                    // --- RENDER MCQ OPTIONS (IF APPLICABLE) ---
                    if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5), // Softer background
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: (item.mcqOptions ?? []).map((opt) {
                            final isCorrect = item.mcqAnswers?.contains(opt.id) ?? false;
                            final String letter = String.fromCharCode(65 + (item.mcqOptions?.indexOf(opt) ?? 0));

                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: isCorrect ? Colors.green.withOpacity(0.05) : Colors.transparent,
                                border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.3) : Colors.transparent), // Soft Green Border
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$letter.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isCorrect ? Colors.green.shade700 : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: MarkdownBody(
                                      data: opt.text ?? '',
                                      styleSheet: MarkdownStyleSheet(
                                        p: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          fontSize: 13,
                                          height: 1.4,
                                          color: isCorrect ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface.withOpacity(0.9),
                                          fontWeight: isCorrect ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                      builders: {'latex': LatexElementBuilder()},
                                      extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                    ),
                                  ),
                                  if (isCorrect) ...[
                                    const SizedBox(width: 8),
                                    // --- CHECK CIRCLE FILL (Perubahan dari double line) ---
                                    Icon(Remix.checkbox_circle_fill, color: Colors.green.shade500, size: 16),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.15)),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // Warna Biru untuk Group
                        _buildMetaTag(Remix.folder_3_line, group?.title ?? AppHelper.translate('unknown'), Colors.blue),

                        // Warna Oranye untuk Mark (karena identik dengan skor/medali)
                        _buildMetaTag(Remix.medal_line, '${item.mark} Marks', Colors.orange),

                        // Warna Teal/Tosca untuk Author
                        if (user?.role == 'admin') _buildMetaTag(Remix.user_3_line, teacher?.name ?? AppHelper.translate('unknown'), Colors.teal),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: kSpacing),
        if (controller.hasMorePages.value)
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: DynamicButton(
              onTap: () {
                SchedulerBinding.instance.addPostFrameCallback((_) {
                  controller.loadMore();
                });
              },
              builder: (isHovered) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      controller.isLoading.value ? EvaIcons.loaderOutline : EvaIcons.downloadOutline,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ],
                );
              },
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
            ),
          ),
        if (ResponsiveBuilder.isMobile(context)) const SafeArea(bottom: true, top: false, child: SizedBox.shrink()),
      ],
    ),
  );

  // Widget helper untuk metadata agar terlihat lebih rapi seperti "Tag" soft pastel
  Widget _buildMetaTag(IconData icon, String text, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withOpacity(0.08), // Soft pastel background
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: baseColor.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: baseColor.withOpacity(0.8)),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: baseColor.withOpacity(0.9),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
