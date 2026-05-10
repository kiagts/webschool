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
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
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
                  child: searchWidget(),
                ),
              ),
              topMenu(isMobile: true),
            ],
          ),
        ),
        const SizedBox(height: kSpacing),
        _buildContentScroll(isMobile: true),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: _buildBreadcrumbs(),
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
        Expanded(child: _buildContentScroll(isMobile: false)),
      ],
    );
  }

  Widget _buildContentScroll({required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) {
        return const SizedBox(
          height: 300,
          child: Center(child: LoadingAnimationWidget()),
        );
      }

      if (controller.currentGroups.isEmpty && controller.displayItems.isEmpty && controller.searchQuery.value.isEmpty) {
        return _buildEmptyState();
      }

      Widget content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (controller.currentGroups.isNotEmpty) ...[
            Text(
              "Folders",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
            const SizedBox(height: 12),
            _buildFolderGrid(),
            const SizedBox(height: 24),
          ],

          if (controller.displayItems.isNotEmpty) ...[
            Text(
              "Questions",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
            const SizedBox(height: 12),
            listItems(),
          ],

          if (controller.searchQuery.value.isNotEmpty && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) ...[
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Text("No questions or folders found matching your search.", style: TextStyle(color: Colors.grey.shade500)),
              ),
            ),
          ],
        ],
      );

      if (isMobile) {
        return Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: content,
        );
      } else {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(kSpacing),
          physics: const BouncingScrollPhysics(),
          child: content,
        );
      }
    });
  }

  Widget _buildBreadcrumbs() {
    return Obx(() {
      List<Widget> trails = [];
      trails.add(
        InkWell(
          onTap: () => controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(6),
          child: Text(
            'Root',
            style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary, fontSize: 14),
          ),
        ),
      );

      for (int i = 0; i < controller.breadcrumbs.length; i++) {
        bool isLast = i == controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(EvaIcons.chevronRightOutline, size: 16, color: Theme.of(context).dividerColor),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: isLast ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Colors.transparent, borderRadius: BorderRadius.circular(6)),
              child: Text(
                controller.breadcrumbs[i].title ?? 'Unknown',
                style: TextStyle(fontWeight: isLast ? FontWeight.bold : FontWeight.w500, color: isLast ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface, fontSize: 13),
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

        PopupMenuButton<int>(
          tooltip: AppHelper.translate('add_new'),
          offset: const Offset(0, 45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          color: Theme.of(context).cardColor,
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
                  const Icon(EvaIcons.folderAddOutline, color: Color(0xFFFFB020), size: 20),
                  const SizedBox(width: 12),
                  Text("New Folder", style: body?.copyWith(fontWeight: FontWeight.w500)),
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
                BoxShadow(color: primary.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 3)),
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

  Widget _buildFolderGrid() {
    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: ResponsiveBuilder.isMobile(context) ? 2 : 4, crossAxisSpacing: 12, mainAxisSpacing: 12, mainAxisExtent: 56),
      itemCount: controller.currentGroups.length,
      itemBuilder: (context, index) {
        final group = controller.currentGroups[index];
        return InkWell(
          onTap: () => controller.enterGroup(group),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
            ),
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                const Icon(EvaIcons.folder, color: Color(0xFFFFB020), size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    group.title ?? 'Untitled',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), size: 18),
                  onSelected: (value) {
                    if (value == 'edit') _showAddFolderDialog(context, existingGroup: group);
                    if (value == 'move') _showMoveGroupDialog(context, group);
                    if (value == 'delete') controller.confirmDeleteGroup(group);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text("Rename", style: TextStyle(fontSize: 13)),
                    ),
                    const PopupMenuItem(
                      value: 'move',
                      child: Text("Move Folder", style: TextStyle(fontSize: 13)),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text("Delete", style: TextStyle(fontSize: 13, color: Colors.redAccent)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget listItems() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      MasonryGridView.count(
        shrinkWrap: true,
        padding: EdgeInsets.only(bottom: 50),
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        itemCount: controller.displayItems.length,
        itemBuilder: (context, index) {
          final item = controller.displayItems[index];
          final isSelected = controller.selectedQuestions.contains(item.id);

          return InkWell(
            onTap: () => _showQuestionOptionsBottomSheet(context, item, index),
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.02) : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.15),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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

                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          '${index + 1}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 10),

                      Expanded(
                        child: Container(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.05), borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              QuestionModel.questionTypeText(item.questionType) ?? '',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary.withOpacity(0.8)),
                            ),
                          ),
                        ),
                      ),

                      PopupMenuButton<String>(
                        icon: Icon(Remix.more_2_fill, color: Colors.grey.shade500, size: 20),
                        tooltip: 'Question Options',
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 3,
                        onSelected: (value) {
                          if (value == 'edit') controller.edit(item);
                          if (value == 'move') _showMoveQuestionDialog(context, item);
                          if (value == 'delete') controller.delete(item);
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Remix.edit_box_line, size: 18, color: Theme.of(context).primaryColor),
                                const SizedBox(width: 10),
                                const Text('Edit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'move',
                            child: Row(
                              children: [
                                Icon(EvaIcons.folderOutline, size: 18),
                                SizedBox(width: 10),
                                Text('Move to Folder', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Remix.delete_bin_4_line, size: 18, color: Colors.red.shade400),
                                const SizedBox(width: 10),
                                Text(
                                  'Delete',
                                  style: TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // KONTEN SOAL PENUH DITAMPILKAN DI SINI SESUAI PERMINTAAN
                  ViewQuestionContent(question: item),

                  const SizedBox(height: 12),
                  Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.15)),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMetaTag(Remix.medal_line, '${item.mark} Marks', Colors.orange),
                      Text(
                        "Detail \u2192",
                        style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      const SizedBox(height: kSpacing),
      if (controller.hasMorePages.value)
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: DynamicButton(
            onTap: () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(controller.isLoading.value ? EvaIcons.loaderOutline : EvaIcons.downloadOutline, color: Colors.white),
                const SizedBox(width: 4),
                Text(controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontSize: 13)),
              ],
            ),
            backgroundColor: Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ),
        ),
    ],
  );

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(EvaIcons.archiveOutline, size: 40, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            "Empty Folder",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          Text("There are no questions or sub-folders here.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildMetaTag(IconData icon, String text, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withOpacity(0.08),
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
            style: TextStyle(fontSize: 11, color: baseColor.withOpacity(0.9), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // --- BOTTOM SHEET UNTUK OPSI JAWABAN & PENJELASAN ---
  void _showQuestionOptionsBottomSheet(BuildContext context, QuestionModel item, int index) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true, // AGAR BOTTOMSHEET MUNCUL DI ATAS BOTTOM NAVIGATION BAR
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 24),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      'Question ${index + 1}',
                      style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // TAMPILKAN FULL CONTENT SOAL DI BOTTOMSHEET
                      ViewQuestionContent(question: item),
                      const SizedBox(height: 24),

                      // Opsi Jawaban MCQ
                      if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                        Text(
                          "Answer Options:",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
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
                                  border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.4) : Colors.transparent),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$letter.',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: isCorrect ? Colors.green.shade700 : Colors.grey.shade500, fontSize: 14),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: MarkdownBody(
                                        data: opt.text ?? '',
                                        styleSheet: MarkdownStyleSheet(
                                          p: TextStyle(fontSize: 14, height: 1.4, color: isCorrect ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface, fontWeight: isCorrect ? FontWeight.w600 : FontWeight.normal),
                                        ),
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                      ),
                                    ),
                                    if (isCorrect) ...[const SizedBox(width: 10), Icon(Icons.check_circle, color: Colors.green.shade600, size: 20)],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ] else ...[
                        Text(
                          "No multiple choice options for this question type.",
                          style: TextStyle(color: Colors.grey.shade500, fontStyle: FontStyle.italic),
                        ),
                      ],

                      // Penjelasan (Explanation)
                      if (item.explanation != null && item.explanation!.trim().isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.blue.withOpacity(0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(EvaIcons.bulbOutline, color: Colors.blue.shade700, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Explanation",
                                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade700, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(item.explanation!, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface, height: 1.5)),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20), // Ekstra padding di bawah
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isEdit ? "Rename Folder" : "New Folder", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: "E.g., Mathematics Grade 10",
            filled: true,
            fillColor: Theme.of(context).canvasColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: TextStyle(color: Colors.grey.shade600)),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(isEdit ? "Update" : "Create", style: const TextStyle(color: Colors.white)),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        contentPadding: const EdgeInsets.only(top: 16, bottom: 8),
        content: SizedBox(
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
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Row(
                    children: [
                      Icon(EvaIcons.homeOutline, color: Theme.of(context).colorScheme.primary, size: 22),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Root (Home)", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          Text("Move to main directory", style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (potentialParents.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Text("No other folders available", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12)),
                ),
              ...potentialParents.map(
                (node) => InkWell(
                  onTap: () {
                    onSelected(node.group.id);
                    Navigator.pop(dialogCtx);
                  },
                  child: Padding(
                    padding: EdgeInsets.only(left: 24.0 + (node.depth * 24.0), right: 24, top: 12, bottom: 12),
                    child: Row(
                      children: [
                        if (node.depth > 0) ...[Icon(EvaIcons.cornerDownRightOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), size: 18), const SizedBox(width: 8)],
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
            child: Text("Cancel", style: TextStyle(color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }
}
