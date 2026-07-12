// question_list_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';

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
  late TextEditingController _searchCtrl;
  Timer? _debounceTimer;

  // Color Palette (Futuristic Clean & Compact - Matched with Reference)
  final Color _bgScaffold = const Color(0xFFF9FAFC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _borderColor = const Color(0xFFE8EEF5);
  final Color _cardBg = Colors.white;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<QuestionListController>(tag: 'list')) {
      controller = Get.find<QuestionListController>(tag: 'list');
    } else {
      controller = Get.put(QuestionListController(context: context), tag: 'list');
    }
    _searchCtrl = TextEditingController();
    _searchCtrl.addListener(() {
      _debounceTimer?.cancel();
      controller.searchQuery.value = _searchCtrl.text;
      _debounceTimer = Timer(const Duration(milliseconds: 500), () {
        controller.updateDisplayItems();
      });
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchCtrl.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuestionListController>(tag: 'list')) {
        Get.delete<QuestionListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    return Scaffold(
      backgroundColor: Colors.transparent, // Tetap transparent agar fluid dengan BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          // HEADER AREA
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
          ),
          const SizedBox(height: 20),
          // MAIN CONTENT AREA
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.015),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Scrolling View
                    Expanded(
                      child: _buildContentScroll(isMobile: isMobile),
                    ),
                    // Footer / Load More
                    _buildFooter(isMobile),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ==========================================
  // HEADERS
  // ==========================================
  Widget _buildDesktopHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('question_bank').toTitleCase(),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black87, letterSpacing: -0.5),
              ),
              const SizedBox(height: 6),
              _buildBreadcrumbs(),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSearchField(width: 240),
            const SizedBox(width: 8),
            _buildTopMenuActions(isMobile: false),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('question_bank').toTitleCase(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        const SizedBox(height: 6),
        _buildBreadcrumbs(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildSearchField()),
            const SizedBox(width: 8),
            _buildTopMenuActions(isMobile: true),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // HEADER COMPONENTS
  // ==========================================
  Widget _buildBreadcrumbs() {
    return Obx(() {
      List<Widget> trails = [];
      trails.add(
        InkWell(
          onTap: () => controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.folder_2_fill, size: 14, color: _primarySoft),
                const SizedBox(width: 6),
                Text(
                  'Root',
                  style: TextStyle(fontWeight: FontWeight.w600, color: _primarySoft, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );

      for (int i = 0; i < controller.breadcrumbs.length; i++) {
        bool isLast = i == controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(Remix.arrow_right_s_line, size: 14, color: Colors.grey.shade400),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isLast ? _primarySoft.withOpacity(0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                controller.breadcrumbs[i].title ?? 'Unknown',
                style: TextStyle(
                  fontWeight: isLast ? FontWeight.w600 : FontWeight.w500,
                  color: isLast ? _primarySoft : Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(children: trails),
      );
    });
  }

  Widget _buildSearchField({double? width}) {
    return SizedBox(
      width: width,
      height: 40,
      child: TextField(
        controller: _searchCtrl,
        style: AppDecoration.inputTextStyle(context),
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: 'Search question...',
              prefixIcon: Icon(Remix.search_line, color: Colors.grey.shade400, size: 16),
              borderRadius: 8,
              bgColor: Colors.white,
            ).copyWith(
              isDense: true,
              suffixIcon: Obx(
                () => controller.searchQuery.value.isNotEmpty
                    ? IconButton(
                        iconSize: 16,
                        splashRadius: 20,
                        onPressed: () {
                          _searchCtrl.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                        icon: Icon(Remix.close_circle_fill, color: Colors.grey.shade400),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
      ),
    );
  }

  Widget _buildTopMenuActions({required bool isMobile}) {
    return Obx(
      () {
        bool allSelected = controller.selectedQuestions.length == controller.displayItems.length;
        return Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Bulk Delete Button
            if (controller.selectedQuestions.isNotEmpty)
              SizedBox(
                height: 40,
                child: DynamicButton(
                  onTap: () => controller.deleteBulk(),
                  backgroundColor: _dangerSoft,
                  borderRadius: BorderRadius.circular(8),
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Delete (${controller.selectedQuestions.length})',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // Select All Button
            if (controller.displayItems.isNotEmpty)
              InkWell(
                onTap: controller.toggleSelectAll,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: allSelected ? _primarySoft.withOpacity(0.1) : Colors.white,
                    border: Border.all(color: allSelected ? _primarySoft.withOpacity(0.5) : Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    allSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                    size: 20,
                    color: allSelected ? _primarySoft : Colors.grey.shade400,
                  ),
                ),
              ),

            // Create Dropdown Menu
            PopupMenuButton<int>(
              tooltip: AppHelper.translate('add_new'),
              offset: const Offset(0, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              color: Colors.white,
              elevation: 4,
              onSelected: (value) async {
                dynamic result;
                if (value == 0) {
                  _showAddFolderDialog(context);
                } else if (value == 1) {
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
                  value: 0,
                  child: Row(
                    children: [
                      const Icon(Remix.folder_add_line, color: Color(0xFFFFB020), size: 18),
                      const SizedBox(width: 10),
                      const Text("New Folder", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                PopupMenuDivider(color: Colors.grey.shade100),
                PopupMenuItem(
                  value: 1,
                  child: Row(
                    children: [
                      Icon(Remix.quill_pen_line, color: _primarySoft, size: 18),
                      const SizedBox(width: 10),
                      Text(AppHelper.translate('add_new').toTitleCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 2,
                  child: Row(
                    children: [
                      const Icon(Remix.file_excel_2_line, color: Colors.teal, size: 18),
                      const SizedBox(width: 10),
                      Text(AppHelper.translate('import_excel').toTitleCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 3,
                  child: Row(
                    children: [
                      Icon(Remix.ri_robot_2_line, color: _primarySoft, size: 18),
                      const SizedBox(width: 10),
                      Text(AppHelper.translate('create_with_ai').toTitleCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
              child: Container(
                height: 40,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16),
                decoration: BoxDecoration(
                  color: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.add_line, color: Colors.white, size: 18),
                    if (!isMobile) ...[
                      const SizedBox(width: 6),
                      const Text(
                        'Create',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(width: 4),
                    const Icon(Remix.arrow_down_s_line, color: Colors.white, size: 16),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // MAIN CONTENT & GRIDS
  // ==========================================
  Widget _buildContentScroll({required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.currentGroups.isEmpty && controller.displayItems.isEmpty && controller.searchQuery.value.isEmpty) {
        return _buildEmptyState();
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.currentGroups.isNotEmpty) ...[
              _buildSectionHeader(title: "Folders", isMobile: isMobile, isFolder: true),
              const SizedBox(height: 12),
              _buildFolderGrid(isMobile),
              const SizedBox(height: 24),
            ],

            if (controller.displayItems.isNotEmpty) ...[
              _buildSectionHeader(title: "Questions", isMobile: isMobile, isFolder: false),
              const SizedBox(height: 12),
              _buildQuestionGrid(isMobile),
            ],

            if (controller.searchQuery.value.isNotEmpty && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Text("No matches found for your search.", style: TextStyle(color: Colors.grey.shade500)),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildSectionHeader({required String title, required bool isMobile, required bool isFolder}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.grey.shade700),
        ),
        Obx(() {
          int cols = 1;
          if (isFolder) {
            cols = isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value;
          } else {
            cols = controller.questionDesktopCols.value;
          }

          IconData icon = (cols > 1) ? Remix.grid_fill : Remix.list_check_2;

          return InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              if (isFolder) {
                controller.toggleFolderColumns(isMobile);
              } else {
                controller.toggleQuestionColumns(isMobile);
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Icon(icon, size: 18, color: Colors.grey.shade400),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFolderGrid(bool isMobile) {
    return Obx(
      () => GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 56,
        ),
        itemCount: controller.currentGroups.length,
        itemBuilder: (context, index) {
          final group = controller.currentGroups[index];
          return _FolderCardWidget(
            group: group,
            isMobile: isMobile,
            isAdmin: user?.role == 'admin' ?? false,
            borderColor: _borderColor,
            primaryColor: _primarySoft,
            onTap: () => controller.enterGroup(group),
            onEdit: () => _showAddFolderDialog(context, existingGroup: group),
            onMove: () => _showMoveGroupDialog(context, group),
            onDelete: () => controller.confirmDeleteGroup(group),
          );
        },
      ),
    );
  }

  Widget _buildQuestionGrid(bool isMobile) {
    return Obx(
      () => MasonryGridView.count(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: isMobile ? 1 : controller.questionDesktopCols.value,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        itemCount: controller.displayItems.length,
        itemBuilder: (context, index) {
          final item = controller.displayItems[index];
          final group = controller.breadcrumbs.isNotEmpty ? controller.breadcrumbs.last : null;
          return _QuestionCardWidget(
            question: item,
            index: index,
            group: group,
            isMobile: isMobile,
            isSelected: controller.selectedQuestions.contains(item.id),
            borderColor: _borderColor,
            primaryColor: _primarySoft,
            onToggleSelect: () => controller.toggleSelection(item.id),
            onEdit: () => controller.edit(item),
            onMove: () => _showMoveQuestionDialog(context, item),
            onDelete: () => controller.delete(item),
            onTap: () => _showQuestionDetailSheet(context, item, index),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
            child: Icon(Remix.inbox_archive_line, size: 48, color: _primarySoft.withOpacity(0.5)),
          ),
          const SizedBox(height: 20),
          const Text(
            "Empty Folder",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 8),
          Text("There are no questions or sub-folders here.", style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
        ],
      ),
    );
  }

  // ==========================================
  // FOOTER (LOAD MORE / STATUS)
  // ==========================================
  Widget _buildFooter(bool isMobile) {
    return Obx(() {
      final isLoading = controller.isLoading.value;
      final hasMore = controller.hasMorePages.value;

      return Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
          border: Border(top: BorderSide(color: _borderColor)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Showing ${controller.displayItems.length} questions in this view',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade500),
            ),
            if (hasMore)
              SizedBox(
                height: 32,
                child: DynamicButton(
                  onTap: isLoading ? () {} : () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
                  backgroundColor: _primarySoft.withOpacity(0.1),
                  hoverColor: _primarySoft.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: _primarySoft, strokeWidth: 2)) else Icon(Remix.download_cloud_2_line, color: _primarySoft, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        isLoading ? 'Loading...' : 'Load More',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primarySoft),
                      ),
                    ],
                  ),
                ),
              )
            else
              const SizedBox.shrink(),
          ],
        ),
      );
    });
  }

  // ==========================================
  // DIALOGS & BOTTOM SHEETS
  // ==========================================
  void _showQuestionDetailSheet(BuildContext context, QuestionModel item, int index) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Question Detail',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black87),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _warningSoft.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _warningSoft.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.medal_line, size: 14, color: _warningSoft),
                        const SizedBox(width: 6),
                        Text(
                          '${item.mark} Marks',
                          style: TextStyle(fontSize: 12, color: _warningSoft.withOpacity(0.9), fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ViewQuestionContent(question: item),
                      const SizedBox(height: 24),

                      if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                        Text(
                          "Options:",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: (item.mcqOptions ?? []).map((opt) {
                              final isCorrect = item.mcqAnswers?.contains(opt.id) ?? false;
                              final String letter = String.fromCharCode(65 + (item.mcqOptions?.indexOf(opt) ?? 0));
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isCorrect ? _successSoft.withOpacity(0.05) : _bgScaffold,
                                  border: Border.all(color: isCorrect ? _successSoft.withOpacity(0.4) : Colors.transparent),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$letter.',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: isCorrect ? _successSoft : Colors.grey.shade500),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: MarkdownBody(
                                        data: opt.text ?? '',
                                        styleSheet: MarkdownStyleSheet(
                                          p: TextStyle(fontSize: 14, color: isCorrect ? Colors.green.shade800 : Colors.black87),
                                        ),
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                      ),
                                    ),
                                    if (isCorrect) Icon(Remix.checkbox_circle_fill, color: _successSoft, size: 18),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],

                      if (item.explanation != null && item.explanation!.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          "Explanation:",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        Text(item.explanation!, style: TextStyle(fontSize: 13, height: 1.5, color: Colors.grey.shade700)),
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddFolderDialog(BuildContext context, {QuestionGroupModel? existingGroup}) {
    final TextEditingController nameCtrl = TextEditingController(text: existingGroup?.title);
    final bool isEdit = existingGroup != null;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isEdit ? "Rename Folder" : "New Folder",
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Colors.black87),
        ),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: "E.g., Mathematics Grade 10",
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Cancel",
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (isEdit) {
                controller.updateGroup(existingGroup.id, nameCtrl.text.trim());
              } else {
                controller.createGroup(nameCtrl.text.trim());
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _primarySoft,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              elevation: 0,
            ),
            child: Text(
              isEdit ? "Update" : "Create",
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showMoveGroupDialog(BuildContext context, QuestionGroupModel group) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents(group.id);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    _buildFolderSelectorDialog(context: context, title: "Move Folder", potentialParents: potentialParents, onSelected: (targetId) => controller.moveGroup(group.id, targetId));
  }

  void _showMoveQuestionDialog(BuildContext context, QuestionModel question) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents(null);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    _buildFolderSelectorDialog(context: context, title: "Move Question", potentialParents: potentialParents, onSelected: (targetId) => controller.moveQuestion(question.id, targetId));
  }

  void _buildFolderSelectorDialog({required BuildContext context, required String title, required List<dynamic> potentialParents, required Function(String?) onSelected}) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87),
        ),
        contentPadding: const EdgeInsets.only(top: 16, bottom: 8),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                InkWell(
                  onTap: () {
                    onSelected(null);
                    Navigator.pop(dialogCtx);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    child: Row(
                      children: [
                        Icon(Remix.home_4_line, color: _primarySoft, size: 24),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Root (Home)",
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                            ),
                            Text("Move to main directory", style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (potentialParents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Text("No other folders available", style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                  ),
                ...potentialParents.map(
                  (node) => InkWell(
                    onTap: () {
                      onSelected(node.group.id);
                      Navigator.pop(dialogCtx);
                    },
                    child: Padding(
                      padding: EdgeInsets.only(left: 24.0 + (node.depth * 24.0), right: 24, top: 14, bottom: 14),
                      child: Row(
                        children: [
                          if (node.depth > 0) ...[Icon(Remix.corner_down_right_line, color: Colors.grey.shade400, size: 18), const SizedBox(width: 8)],
                          const Icon(Remix.folder_2_fill, color: Color(0xFFFFB020), size: 20),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              node.group.title ?? 'Untitled',
                              style: const TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.w500),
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
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              "Cancel",
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// CUSTOM WIDGETS (STYLED TO MATCH NEW LAYOUT)
// =========================================================================

class _FolderCardWidget extends StatefulWidget {
  final QuestionGroupModel group;
  final bool isMobile;
  final bool isAdmin;
  final Color borderColor;
  final Color primaryColor;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  const _FolderCardWidget({
    required this.group,
    required this.isMobile,
    required this.isAdmin,
    required this.borderColor,
    required this.primaryColor,
    required this.onTap,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
  });

  @override
  State<_FolderCardWidget> createState() => _FolderCardWidgetState();
}

class _FolderCardWidgetState extends State<_FolderCardWidget> {
  bool isHovered = false;
  Offset? _tapPosition;

  void _showMenuManual() {
    if (_tapPosition == null) return;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(_tapPosition!.dx, _tapPosition!.dy, _tapPosition!.dx, _tapPosition!.dy),
      items: [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Remix.edit_box_line, size: 16, color: widget.primaryColor),
              const SizedBox(width: 10),
              const Text("Rename", style: TextStyle(fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'move',
          child: Row(
            children: [
              Icon(Remix.folder_transfer_line, size: 16),
              SizedBox(width: 10),
              Text("Move Folder", style: TextStyle(fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Remix.delete_bin_4_line, size: 16, color: Colors.redAccent),
              SizedBox(width: 10),
              Text("Delete", style: TextStyle(fontSize: 13, color: Colors.redAccent)),
            ],
          ),
        ),
      ],
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ).then((value) {
      if (value == 'edit') widget.onEdit();
      if (value == 'move') widget.onMove();
      if (value == 'delete') widget.onDelete();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTapDown: (details) => _tapPosition = details.globalPosition,
        onSecondaryTapDown: (details) {
          _tapPosition = details.globalPosition;
          _showMenuManual();
        },
        onLongPress: _showMenuManual,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isHovered ? widget.primaryColor.withOpacity(0.4) : widget.borderColor),
            boxShadow: isHovered ? [BoxShadow(color: widget.primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))] : [],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Remix.folder_3_fill, color: Color(0xFFFFB020), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.group.title ?? 'Untitled',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!widget.isMobile)
                AnimatedOpacity(
                  opacity: isHovered ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: IconButton(
                    icon: Icon(Remix.more_2_fill, color: Colors.grey.shade400, size: 20),
                    splashRadius: 20,
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                    onPressed: _showMenuManual,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionCardWidget extends StatefulWidget {
  final QuestionModel question;
  final int index;
  final QuestionGroupModel? group;
  final bool isMobile;
  final bool isSelected;
  final Color borderColor;
  final Color primaryColor;
  final VoidCallback onToggleSelect;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const _QuestionCardWidget({
    required this.question,
    required this.index,
    required this.group,
    required this.isMobile,
    required this.isSelected,
    required this.borderColor,
    required this.primaryColor,
    required this.onToggleSelect,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
    required this.onTap,
  });

  @override
  State<_QuestionCardWidget> createState() => _QuestionCardWidgetState();
}

class _QuestionCardWidgetState extends State<_QuestionCardWidget> {
  bool isHovered = false;
  Offset? _tapPosition;

  void _showMenuManual() {
    if (_tapPosition == null) return;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(_tapPosition!.dx, _tapPosition!.dy, _tapPosition!.dx, _tapPosition!.dy),
      items: [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Remix.edit_box_line, size: 16, color: widget.primaryColor),
              const SizedBox(width: 10),
              const Text('Edit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'move',
          child: Row(
            children: [
              Icon(Remix.folder_transfer_line, size: 16),
              SizedBox(width: 10),
              Text('Move to Folder', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Remix.delete_bin_4_line, size: 16, color: Colors.red.shade400),
              const SizedBox(width: 10),
              const Text(
                'Delete',
                style: TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ).then((value) {
      if (value == 'edit') widget.onEdit();
      if (value == 'move') widget.onMove();
      if (value == 'delete') widget.onDelete();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (details) => _tapPosition = details.globalPosition,
        onSecondaryTapDown: (details) {
          _tapPosition = details.globalPosition;
          _showMenuManual();
        },
        onLongPress: _showMenuManual,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: widget.isSelected ? widget.primaryColor.withOpacity(0.02) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isSelected ? widget.primaryColor.withOpacity(0.5) : (isHovered ? widget.primaryColor.withOpacity(0.3) : widget.borderColor),
              width: 1,
            ),
            boxShadow: isHovered || widget.isSelected ? [BoxShadow(color: widget.primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))] : [],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: widget.isSelected,
                      onChanged: (val) => widget.onToggleSelect(),
                      activeColor: widget.primaryColor,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      '#${widget.index + 1}',
                      style: TextStyle(fontSize: 11, color: widget.primaryColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Text(
                          QuestionModel.questionTypeText(widget.question.questionType) ?? '',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  if (!widget.isMobile)
                    AnimatedOpacity(
                      opacity: isHovered ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: IconButton(
                        icon: Icon(Remix.more_2_fill, color: Colors.grey.shade400, size: 18),
                        constraints: const BoxConstraints(),
                        padding: EdgeInsets.zero,
                        splashRadius: 20,
                        onPressed: _showMenuManual,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ViewQuestionContent(question: widget.question),
              const SizedBox(height: 14),
              Divider(height: 1, color: Colors.grey.shade100),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMetaTag(Remix.medal_line, '${widget.question.mark} Marks', const Color(0xFFF6C23E)),
                  Icon(Remix.arrow_right_s_line, size: 16, color: Colors.grey.shade300),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaTag(IconData icon, String text, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: baseColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 10, color: baseColor.withOpacity(0.9), fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
