import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

import '../controllers/online_exam_question_management_controller.dart';

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({required this.child, required this.height});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

class OnlineExamQuestionManagementScreen extends StatefulWidget {
  final List<dynamic> questions;
  final void Function(List<dynamic> updatedQuestionIds) onSave;

  const OnlineExamQuestionManagementScreen({
    super.key,
    required this.questions,
    required this.onSave,
  });

  @override
  State<OnlineExamQuestionManagementScreen> createState() => _OnlineExamQuestionManagementScreenState();
}

class _OnlineExamQuestionManagementScreenState extends State<OnlineExamQuestionManagementScreen> {
  late OnlineExamQuestionManagementController _controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  final UserModel? user = Get.find<UserController>().userData.value;

  final RxInt _activeTabIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(
      OnlineExamQuestionManagementController(context: context),
      tag: 'online_exam_question_${widget.questions.hashCode}',
    );
    _controller.initializeQuestions(widget.questions);
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<OnlineExamQuestionManagementController>(tag: 'online_exam_question_${widget.questions.hashCode}', force: true);
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _controller.updateDisplayQuestions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text("Manage Exam Questions", style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: DynamicButton(
              onTap: () {
                widget.onSave(_controller.addedQuestionIds.toList());
                Navigator.pop(context);
              },
              builder: (isHovered) => Text(
                AppHelper.translate('save').toTitleCase(),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              minimumSize: const Size(60, 40),
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. TABS
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyHeaderDelegate(
              height: 56,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                ),
                child: _buildCompactTabs(),
              ),
            ),
          ),

          // 2. SEARCH, BREADCRUMB & BATCH ACTIONS
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: 6),
              child: Obx(
                    () => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCompactSearchBar(),
                    if (_activeTabIndex.value == 1) ...[
                      const SizedBox(height: 10),
                      _buildBreadcrumbs(),
                    ],
                    const SizedBox(height: 10),
                    _buildBatchActionsRow(),
                    const SizedBox(height: 5),
                  ],
                ),
              ),
            ),
          ),

          // 3. CONTENT
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
              child: Obx(() {
                if (_activeTabIndex.value == 0) return _buildAddedQuestionsContent();
                return _buildBrowseContent();
              }),
            ),
          ),
        ],
      ),
    );
  }

  // --- COMPACT UI COMPONENTS ---

  Widget _buildCompactTabs() {
    return Obx(() {
      return Container(
        height: 50,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildTabItem(
                index: 0,
                title: 'Added (${_controller.totalAddedItems.value})',
                icon: EvaIcons.checkmarkCircle2Outline,
                isActive: _activeTabIndex.value == 0,
              ),
            ),
            Expanded(
              child: _buildTabItem(
                index: 1,
                title: 'Browse Bank',
                icon: EvaIcons.folderOutline,
                isActive: _activeTabIndex.value == 1,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildTabItem({required int index, required String title, required IconData icon, required bool isActive}) {
    return InkWell(
      onTap: () {
        _activeTabIndex.value = index;
        _searchTextController.clear();
        _controller.searchQuery.value = '';
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4, offset: const Offset(0, 1))] : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                color: isActive ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactSearchBar() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: TextField(
        controller: _searchTextController,
        onChanged: _onSearchTextChanged,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: _activeTabIndex.value == 0 ? "Search added questions..." : "Search folders or questions...",
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.normal),
          prefixIcon: Icon(EvaIcons.searchOutline, size: 20, color: Colors.grey.shade400),
          suffixIcon: IconButton(
            iconSize: 18,
            onPressed: () {
              _searchTextController.clear();
              _controller.searchQuery.value = '';
              _debounceTimer?.cancel();
              if (_activeTabIndex.value == 1) {
                _controller.refreshDirectory();
              } else {
                _controller.updateDisplayQuestions();
              }
            },
            icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildBreadcrumbs() {
    return Obx(() {
      List<Widget> trails = [];
      trails.add(
        InkWell(
          onTap: () => _controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              'Root',
              style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary, fontSize: 12),
            ),
          ),
        ),
      );

      for (int i = 0; i < _controller.breadcrumbs.length; i++) {
        bool isLast = i == _controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(EvaIcons.chevronRightOutline, size: 16, color: Theme.of(context).dividerColor),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => _controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: isLast ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Colors.transparent, borderRadius: BorderRadius.circular(6)),
              child: Text(
                _controller.breadcrumbs[i].title ?? 'Unknown',
                style: TextStyle(fontWeight: isLast ? FontWeight.bold : FontWeight.w500, color: isLast ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface, fontSize: 12),
              ),
            ),
          ),
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: trails),
      );
    });
  }

  Widget _buildBatchActionsRow() {
    return Obx(() {
      if (_activeTabIndex.value == 0 && _controller.displayAddedQuestions.isNotEmpty) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            InkWell(
              onTap: () {
                _controller.removeAllAddedQuestions();
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Remix.delete_bin_line, size: 14, color: Colors.red),
                    SizedBox(width: 6),
                    Text(
                      "Remove All Added",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      else if (_activeTabIndex.value == 1 && _controller.displayQuestions.isNotEmpty) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            InkWell(
              onTap: () {
                _controller.addAllDisplayedQuestions();
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.add_line, size: 14, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      "Add All Loaded",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return const SizedBox.shrink();
    });
  }

  // --- CONTENT BUILDERS ---

  Widget _buildAddedQuestionsContent() {
    if (_controller.isLoading.value && _controller.displayAddedQuestions.isEmpty) {
      return const SizedBox(height: 150, child: LoadingAnimationWidget());
    }

    if (_controller.displayAddedQuestions.isEmpty) {
      return _buildEmptyState(icon: EvaIcons.inboxOutline, title: "No Questions Added", subtitle: "Switch to 'Browse Bank' to add some.");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MasonryGridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 80),
          crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          itemCount: _controller.displayAddedQuestions.length,
          itemBuilder: (context, index) {
            return _buildCompactQuestionCard(_controller.displayAddedQuestions[index], index);
          },
        ),
        if (_controller.hasMoreAddedPages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: DynamicButton(
                onTap: () => _controller.loadMoreAddedQuestions(),
                builder: (isHovered) => const Text("Load More", style: TextStyle(color: Colors.white, fontSize: 12)),
                minimumSize: const Size(100, 36),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBrowseContent() {
    if (_controller.isLoading.value && _controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty) {
      return const SizedBox(height: 150, child: Center(child: LoadingAnimationWidget()));
    }

    if (_controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty && _controller.searchQuery.value.isEmpty) {
      return _buildEmptyState(icon: EvaIcons.folderOutline, title: "Empty Folder", subtitle: "There are no questions here.");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_controller.currentGroups.isNotEmpty) ...[
          Text(
            "FOLDERS",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: ResponsiveBuilder.isMobile(context) ? 2 : 4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 45,
            ),
            itemCount: _controller.currentGroups.length,
            itemBuilder: (context, index) {
              final group = _controller.currentGroups[index];
              return InkWell(
                onTap: () => _controller.enterGroup(group),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      const Icon(EvaIcons.folder, color: Color(0xFFFFB020), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          group.title ?? 'Untitled',
                          style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface, fontSize: 12),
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
          const SizedBox(height: 16),
        ],

        if (_controller.displayQuestions.isNotEmpty) ...[
          Text(
            "QUESTIONS",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          const SizedBox(height: 8),
          MasonryGridView.count(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 80),
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            itemCount: _controller.displayQuestions.length,
            itemBuilder: (context, index) {
              return _buildCompactQuestionCard(_controller.displayQuestions[index], index);
            },
          ),
        ],

        if (_controller.searchQuery.value.isNotEmpty && _controller.displayQuestions.isEmpty && _controller.currentGroups.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(30.0),
              child: Text("No matches found.", style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
            ),
          ),

        if (_controller.hasMorePages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: DynamicButton(
                onTap: () => _controller.loadMore(),
                builder: (isHovered) => const Text("Load More", style: TextStyle(color: Colors.white, fontSize: 12)),
                minimumSize: const Size(100, 36),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }

  // --- VERY COMPACT QUESTION CARD ---
  Widget _buildCompactQuestionCard(QuestionModel question, int index) {
    return Obx(() {
      final isAdded = _controller.addedQuestionIds.contains(question.id);
      final bool isAddedTab = _activeTabIndex.value == 0;
      final String groupName = _controller.getGroupName(question.groupId);

      return InkWell(
        onTap: () => _showQuestionDetailsBottomSheet(context, question, index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isAdded ? Theme.of(context).colorScheme.primary.withOpacity(0.04) : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isAdded ? Theme.of(context).colorScheme.primary.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.1),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Wrapper untuk Tipe Pertanyaan dan Label Folder (Hanya tampil di tab Added)
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            QuestionModel.questionTypeText(question.questionType) ?? '',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                          ),
                        ),
                        // Menampilkan Tag Nama Grup jika di Tab Added dan ada Folder-nya
                        if (isAddedTab && question.groupId != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Theme.of(context).dividerColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(EvaIcons.folderOutline, size: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    groupName,
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Tombol Add/Remove
                  InkWell(
                    onTap: () => _controller.toggleQuestionSelection(question),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isAdded ? Colors.red.withOpacity(0.1) : Theme.of(context).colorScheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(isAdded ? Remix.delete_bin_line : Remix.add_line, size: 14, color: isAdded ? Colors.red : Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            isAdded ? "Remove" : "Add",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isAdded ? Colors.red : Theme.of(context).colorScheme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              ViewQuestionContent(question: question),

              const SizedBox(height: 10),
              Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
              const SizedBox(height: 8),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${question.mark} Marks',
                    style: const TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold),
                  ),
                  Icon(Remix.arrow_right_s_line, size: 16, color: Colors.grey.shade400),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12)),
        ],
      ),
    );
  }

  // --- DETAIL BOTTOM SHEET ---
  void _showQuestionDetailsBottomSheet(BuildContext context, QuestionModel item, int index) {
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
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
                  Text(
                    'Question Options',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      QuestionModel.questionTypeText(item.questionType) ?? '',
                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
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
                      ViewQuestionContent(question: item),
                      const SizedBox(height: 24),

                      if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                        Text(
                          "Answer Options:",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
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
                                  border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.4) : Colors.transparent),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$letter.',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: isCorrect ? Colors.green.shade700 : Colors.grey.shade500, fontSize: 13),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: MarkdownBody(
                                        data: opt.text ?? '',
                                        styleSheet: MarkdownStyleSheet(
                                          p: TextStyle(fontSize: 13, height: 1.4, color: isCorrect ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface, fontWeight: isCorrect ? FontWeight.w600 : FontWeight.normal),
                                        ),
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                      ),
                                    ),
                                    if (isCorrect) ...[const SizedBox(width: 10), Icon(Icons.check_circle, color: Colors.green.shade600, size: 18)],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ] else ...[
                        Text(
                          "No multiple choice options for this question type.",
                          style: TextStyle(color: Colors.grey.shade500, fontStyle: FontStyle.italic, fontSize: 12),
                        ),
                      ],

                      if (item.explanation != null && item.explanation!.trim().isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue.withOpacity(0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(EvaIcons.bulbOutline, color: Colors.blue.shade700, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    "Explanation",
                                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade700, fontSize: 12),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(item.explanation!, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface, height: 1.5)),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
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
}