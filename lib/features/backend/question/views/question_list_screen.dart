import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../utils/ui/app_dialog.dart';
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

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MobileAppbar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
            child: _buildBreadcrumbs(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: _buildSearchWidget(),
                  ),
                ),
                _buildTopMenu(isMobile: true),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildContentScroll(isMobile: true)),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          const DesktopAppBar(),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 24,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildDesktopHeader(),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                  Expanded(child: _buildContentScroll(isMobile: false)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP HEADER (Menyatukan Title & Breadcrumbs) ---
  Widget _buildDesktopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('question_bank').toTitleCase(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    letterSpacing: -0.3,
                  ),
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
              SizedBox(width: 240, child: _buildSearchWidget()),
              const SizedBox(width: 16),
              _buildTopMenu(isMobile: false),
            ],
          ),
        ],
      ),
    );
  }

  // --- BREADCRUMBS ---
  Widget _buildBreadcrumbs() {
    return Obx(() {
      List<Widget> trails = [];
      trails.add(
        InkWell(
          onTap: () => controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Root',
              style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary, fontSize: 13),
            ),
          ),
        ),
      );

      for (int i = 0; i < controller.breadcrumbs.length; i++) {
        bool isLast = i == controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(EvaIcons.chevronRightOutline, size: 16, color: Theme.of(context).dividerColor),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: isLast ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
              child: Text(
                controller.breadcrumbs[i].title ?? 'Unknown',
                style: TextStyle(fontWeight: isLast ? FontWeight.bold : FontWeight.w500, color: isLast ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontSize: 12),
              ),
            ),
          ),
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: trails),
      );
    });
  }

  // --- SEARCH WIDGET ---
  Widget _buildSearchWidget() => Obx(() {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withOpacity(0.05), // Disesuaikan agar flat clean
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _searchTextController,
        onChanged: _onSearchTextChanged,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: AppHelper.translate('search_here').toSentenceCase(),
          hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 14),
          prefixIcon: Icon(EvaIcons.searchOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          suffixIcon: controller.searchQuery.value.isNotEmpty
              ? IconButton(
                  iconSize: 18,
                  onPressed: () {
                    _searchTextController.clear();
                    controller.searchQuery.value = '';
                    _debounceTimer?.cancel();
                    controller.updateDisplayItems();
                  },
                  icon: Icon(EvaIcons.closeCircle, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                )
              : const SizedBox.shrink(),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  });

  // --- TOP MENU ---
  Widget _buildTopMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: isMobile ? 8 : kSpacing,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Obx(() {
          if (controller.selectedQuestions.isNotEmpty) {
            return DynamicButton(
              onTap: () => controller.deleteBulk(),
              backgroundColor: Colors.red.shade600,
              hoverColor: Colors.red.shade800,
              minimumSize: const Size(42, 42),
              borderRadius: BorderRadius.circular(10),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 18),
                  if (!isMobile) ...[
                    const SizedBox(width: 8),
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

        Obx(() {
          if (controller.displayItems.isNotEmpty) {
            bool allSelected = controller.selectedQuestions.length == controller.displayItems.length;
            return InkWell(
              onTap: controller.toggleSelectAll,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: allSelected ? primary.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
                  border: Border.all(color: allSelected ? primary.withOpacity(0.5) : Colors.transparent),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(allSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line, size: 22, color: allSelected ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
            );
          }
          return const SizedBox.shrink();
        }),

        PopupMenuButton<int>(
          tooltip: AppHelper.translate('add_new'),
          offset: const Offset(0, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Theme.of(context).cardColor,
          elevation: 6,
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
            } else if (value == 4) {
              await controller.migrateGroupAuthorNames();
            }
            if (result != null) await controller.refreshData();
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 0,
              child: Row(
                children: [
                  const Icon(EvaIcons.folderAddOutline, color: Color(0xFFFFB020), size: 20),
                  const SizedBox(width: 12),
                  Text("New Folder", style: body?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 1,
              child: Row(
                children: [
                  Icon(EvaIcons.editOutline, color: primary, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 2,
              child: Row(
                children: [
                  const Icon(EvaIcons.uploadOutline, color: Colors.teal, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('import_excel').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 3,
              child: Row(
                children: [
                  const Icon(EvaIcons.bulbOutline, color: Colors.blueAccent, size: 20),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('create_with_ai').toTitleCase(), style: body?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            if (user?.role == 'admin') ...[
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 4,
                child: Row(
                  children: [
                    const Icon(EvaIcons.syncOutline, color: Colors.deepPurple, size: 20),
                    const SizedBox(width: 12),
                    Text("Sync Folder Authors", style: body?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ],
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(color: primary.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 3)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(EvaIcons.plus, color: Colors.white, size: 20),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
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

  // Helper Custom Toggle Header
  Widget _buildSectionHeader({
    required String title,
    required bool isMobile,
    required bool isFolder,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        Obx(() {
          int cols = 1;
          if (isFolder) {
            cols = isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value;
          } else {
            cols = controller.questionDesktopCols.value;
          }

          IconData icon = (cols > 1) ? EvaIcons.gridOutline : EvaIcons.listOutline;

          return IconButton(
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Toggle Grid View',
            icon: Icon(icon, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            onPressed: () {
              if (isFolder) {
                controller.toggleFolderColumns(isMobile);
              } else {
                controller.toggleQuestionColumns(isMobile);
              }
            },
          );
        }),
      ],
    );
  }

  // --- CONTENT SCROLL ---
  Widget _buildContentScroll({required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.currentGroups.isEmpty && controller.displayItems.isEmpty && controller.searchQuery.value.isEmpty) {
        return _buildEmptyState();
      }

      Widget content = Column(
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
            if (isMobile)
              Text(
                "Questions",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              )
            else
              _buildSectionHeader(title: "Questions", isMobile: isMobile, isFolder: false),

            const SizedBox(height: 12),
            listItems(isMobile),
          ],

          if (controller.searchQuery.value.isNotEmpty && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) ...[
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Text("No matches found for your search.", style: TextStyle(color: Colors.grey.shade500)),
              ),
            ),
          ],

          const SizedBox(height: 80),
        ],
      );

      // Selalu bungkus dengan SingleChildScrollView untuk menghindari Overflow
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isMobile ? 0 : kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: content,
      );
    });
  }

  Widget _buildFolderGrid(bool isMobile) {
    return Obx(
      () => GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: 68,
        ),
        itemCount: controller.currentGroups.length,
        itemBuilder: (context, index) {
          final group = controller.currentGroups[index];
          return _FolderCardWidget(
            group: group,
            isMobile: isMobile,
            isAdmin: user?.role == 'admin' ?? false,
            onTap: () => controller.enterGroup(group),
            onEdit: () => _showAddFolderDialog(context, existingGroup: group),
            onMove: () => _showMoveGroupDialog(context, group),
            onDelete: () => controller.confirmDeleteGroup(group),
          );
        },
      ),
    );
  }

  Widget listItems(bool isMobile) => Obx(
    () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MasonryGridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: isMobile ? 1 : controller.questionDesktopCols.value,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          itemCount: controller.displayItems.length,
          itemBuilder: (context, index) {
            return Obx(
              () {
                final item = controller.displayItems[index];
                final group = controller.breadcrumbs.isNotEmpty ? controller.breadcrumbs.last : null;
                final teacher = controller.teachers.firstWhereOrNull((element) => element.id == item.authorId);
                return _QuestionCardWidget(
                  question: item,
                  index: index,
                  group: group,
                  teacher: teacher,
                  isMobile: isMobile,
                  isAdmin: user?.role == 'admin',
                  isSelected: controller.selectedQuestions.contains(item.id),
                  onToggleSelect: () => controller.toggleSelection(item.id),
                  onEdit: () => controller.edit(item),
                  onMove: () => _showMoveQuestionDialog(context, item),
                  onDelete: () => controller.delete(item),
                  onTap: () => _showQuestionDetailSheet(context, item, index),
                );
              },
            );
          },
        ),
        const SizedBox(height: 24),
        if (controller.hasMorePages.value)
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: DynamicButton(
              onTap: () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(controller.isLoading.value ? EvaIcons.loaderOutline : EvaIcons.downloadOutline, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              borderRadius: BorderRadius.circular(10),
              minimumSize: const Size(120, 45),
            ),
          ),
      ],
    ),
  );

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.08), shape: BoxShape.circle),
            child: Icon(EvaIcons.archiveOutline, size: 48, color: Theme.of(context).colorScheme.primary.withOpacity(0.5)),
          ),
          const SizedBox(height: 20),
          Text(
            "Empty Folder",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
          const SizedBox(height: 8),
          Text("There are no questions or sub-folders here.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 14)),
        ],
      ),
    );
  }

  // --- DETAIL BOTTOM SHEET (TAMPILAN PENUH) ---
  void _showQuestionDetailSheet(BuildContext context, QuestionModel item, int index) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          padding: const EdgeInsets.only(top: 16, left: 20, right: 20, bottom: 20),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Detail Soal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.medal_line, size: 14, color: Colors.orange.withOpacity(0.8)),
                        const SizedBox(width: 6),
                        Text(
                          '${item.mark} Marks',
                          style: TextStyle(fontSize: 12, color: Colors.orange.withOpacity(0.9), fontWeight: FontWeight.w600),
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
                          "Pilihan Jawaban:",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: (item.mcqOptions ?? []).map((opt) {
                              final isCorrect = item.mcqAnswers?.contains(opt.id) ?? false;
                              final String letter = String.fromCharCode(65 + (item.mcqOptions?.indexOf(opt) ?? 0));
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isCorrect ? Colors.green.withOpacity(0.05) : Theme.of(context).scaffoldBackgroundColor,
                                  border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.3) : Colors.transparent),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$letter.',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: isCorrect ? Colors.green.shade700 : Colors.grey.shade500),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: MarkdownBody(
                                        data: opt.text ?? '',
                                        styleSheet: MarkdownStyleSheet(
                                          p: TextStyle(fontSize: 14, color: isCorrect ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface),
                                        ),
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                      ),
                                    ),
                                    if (isCorrect) const Icon(Remix.checkbox_circle_fill, color: Colors.green, size: 18),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],

                      if (item.explanation != null && item.explanation!.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          "Penjelasan:",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        Text(item.explanation!, style: const TextStyle(fontSize: 13, height: 1.5)),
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
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(isEdit ? "Rename Folder" : "New Folder", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: "E.g., Mathematics Grade 10",
            filled: true,
            fillColor: Theme.of(context).canvasColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.2)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.2)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.all(16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Cancel",
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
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
              backgroundColor: Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              elevation: 0,
            ),
            child: Text(
              isEdit ? "Update" : "Create",
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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

  void _buildFolderSelectorDialog({required BuildContext context, required String title, required List<FolderNode> potentialParents, required Function(String?) onSelected}) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        contentPadding: const EdgeInsets.only(top: 16, bottom: 8),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 700),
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
                        Icon(EvaIcons.homeOutline, color: Theme.of(context).colorScheme.primary, size: 24),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Root (Home)", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                            Text("Move to main directory", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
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
                    child: Text("No other folders available", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13)),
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
                          if (node.depth > 0) ...[Icon(EvaIcons.cornerDownRightOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), size: 20), const SizedBox(width: 8)],
                          const Icon(EvaIcons.folderOutline, color: Color(0xFFFFB020), size: 22),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              node.group.title ?? 'Untitled',
                              style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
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
        actionsPadding: const EdgeInsets.all(16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              "Cancel",
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// CUSTOM WIDGETS
// =========================================================================

class _FolderCardWidget extends StatefulWidget {
  final QuestionGroupModel group;
  final bool isMobile;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  const _FolderCardWidget({
    required this.group,
    required this.isMobile,
    required this.isAdmin,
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
        const PopupMenuItem(
          value: 'edit',
          child: Text("Rename", style: TextStyle(fontSize: 14)),
        ),
        const PopupMenuItem(
          value: 'move',
          child: Text("Move Folder", style: TextStyle(fontSize: 14)),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Text("Delete", style: TextStyle(fontSize: 14, color: Colors.redAccent)),
        ),
      ],
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(isHovered ? 0.3 : 0.1)),
            boxShadow: isHovered ? [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))] : [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 4, offset: const Offset(0, 2))],
          ),
          padding: const EdgeInsets.only(left: 14, right: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(EvaIcons.folder, color: Color(0xFFFFB020), size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.group.title ?? 'Untitled',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (widget.isAdmin && widget.group.authorName != null && widget.group.authorName!.isNotEmpty)
                        Text(
                          'By ${widget.group.authorName}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ),
              if (!widget.isMobile)
                AnimatedOpacity(
                  opacity: isHovered ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: PopupMenuButton<String>(
                      icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), size: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      onSelected: (value) {
                        if (value == 'edit') widget.onEdit();
                        if (value == 'move') widget.onMove();
                        if (value == 'delete') widget.onDelete();
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text("Rename", style: TextStyle(fontSize: 14)),
                        ),
                        const PopupMenuItem(
                          value: 'move',
                          child: Text("Move Folder", style: TextStyle(fontSize: 14)),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text("Delete", style: TextStyle(fontSize: 14, color: Colors.redAccent)),
                        ),
                      ],
                    ),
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
  final UserModel? teacher;
  final bool isMobile;
  final bool isAdmin;
  final bool isSelected;
  final VoidCallback onToggleSelect;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const _QuestionCardWidget({
    required this.question,
    required this.index,
    required this.group,
    required this.teacher,
    required this.isMobile,
    required this.isAdmin,
    required this.isSelected,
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
              Icon(Remix.edit_box_line, size: 18, color: Theme.of(context).primaryColor),
              const SizedBox(width: 12),
              const Text('Edit', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'move',
          child: Row(
            children: [
              Icon(EvaIcons.folderOutline, size: 18),
              SizedBox(width: 12),
              Text('Move to Folder', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Remix.delete_bin_4_line, size: 18, color: Colors.red.shade400),
              const SizedBox(width: 12),
              const Text(
                'Delete',
                style: TextStyle(fontSize: 14, color: Colors.red, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
            color: widget.isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.02) : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(isHovered ? 0.3 : 0.1),
              width: 1,
            ),
            boxShadow: isHovered || widget.isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 6))] : [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 6, offset: const Offset(0, 2))],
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
                      activeColor: Theme.of(context).colorScheme.primary,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      '#${widget.index + 1}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    child: Container(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.05), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          QuestionModel.questionTypeText(widget.question.questionType) ?? '',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary.withOpacity(0.8)),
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
                      child: PopupMenuButton<String>(
                        icon: Icon(Remix.more_2_fill, color: Colors.grey.shade500, size: 20),
                        tooltip: 'Question Options',
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 4,
                        onSelected: (value) {
                          if (value == 'edit') widget.onEdit();
                          if (value == 'move') widget.onMove();
                          if (value == 'delete') widget.onDelete();
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Remix.edit_box_line, size: 18, color: Theme.of(context).primaryColor),
                                const SizedBox(width: 12),
                                const Text('Edit', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'move',
                            child: Row(
                              children: [
                                Icon(EvaIcons.folderOutline, size: 18),
                                SizedBox(width: 12),
                                Text('Move to Folder', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Remix.delete_bin_4_line, size: 18, color: Colors.red.shade400),
                                const SizedBox(width: 12),
                                const Text(
                                  'Delete',
                                  style: TextStyle(fontSize: 14, color: Colors.red, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              ViewQuestionContent(question: widget.question),

              const SizedBox(height: 14),
              Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.15)),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMetaTag(context, Remix.medal_line, '${widget.question.mark} Marks', Colors.orange),
                  Icon(Remix.arrow_right_s_line, size: 18, color: Colors.grey.shade400),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaTag(BuildContext context, IconData icon, String text, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: baseColor.withOpacity(0.8)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 11, color: baseColor.withOpacity(0.9), fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
