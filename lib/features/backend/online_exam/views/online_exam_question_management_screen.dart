import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

import '../controllers/online_exam_question_management_controller.dart';

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  final Color backgroundColor;

  _StickyHeaderDelegate({required this.child, required this.height, required this.backgroundColor});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: child,
    );
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child || oldDelegate.backgroundColor != backgroundColor;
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
  late TextEditingController _searchCtrl;
  Timer? _debounceTimer;
  final UserModel? user = Get.find<UserController>().userData.value;

  final RxInt _activeTabIndex = 0.obs;

  // Color Palette senada dengan QuizQuestionManagementScreen (Soft Modern Colors)
  final Color _bgScaffold = const Color(0xFFF9FAFC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _warningSoft = const Color(0xFFF6C23E);

  @override
  void initState() {
    super.initState();
    _controller = Get.put(
      OnlineExamQuestionManagementController(context: context),
      tag: 'online_exam_question_${widget.questions.hashCode}',
    );
    _controller.initializeQuestions(widget.questions);
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchCtrl.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<OnlineExamQuestionManagementController>(tag: 'online_exam_question_${widget.questions.hashCode}')) {
        Get.delete<OnlineExamQuestionManagementController>(tag: 'online_exam_question_${widget.questions.hashCode}', force: true);
      }
    });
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
    final theme = Theme.of(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("manage_exam_questions"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        leading: IconButton(
          icon: Icon(EvaIcons.arrowBack, color: theme.colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DynamicButton(
              onTap: () {
                widget.onSave(_controller.addedQuestionIds.toList());
                Navigator.pop(context);
              },
              builder: (isHovered) => Text(
                AppHelper.translate('save').toTitleCase(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              backgroundColor: _primarySoft,
              hoverColor: _primarySoft.withOpacity(0.8),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // Wrapper Max 1000
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.06)) : null,
              boxShadow: isDesktop ? [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))] : [],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // 1. TABS (Sticky di atas)
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _StickyHeaderDelegate(
                      height: 60,
                      backgroundColor: theme.cardColor,
                      child: Container(
                        padding: EdgeInsets.only(left: isDesktop ? 24 : 16, right: isDesktop ? 24 : 16, top: 16, bottom: 4),
                        alignment: Alignment.center,
                        child: _buildCompactTabs(),
                      ),
                    ),
                  ),

                  // 2. SEARCH, BREADCRUMB & BATCH ACTIONS
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 16, vertical: 12),
                      child: Obx(
                        () => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCompactSearchBar(),
                            if (_activeTabIndex.value == 1) ...[
                              const SizedBox(height: 12),
                              _buildBreadcrumbs(),
                            ],
                            const SizedBox(height: 10),
                            _buildBatchActionsRow(),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 3. MAIN CONTENT
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 16),
                      child: Obx(() {
                        if (_activeTabIndex.value == 0) return _buildAddedQuestionsContent();
                        return _buildBrowseContent();
                      }),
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

  // --- UI COMPONENTS ---

  Widget _buildCompactTabs() {
    final theme = Theme.of(context);
    return Obx(() {
      return Container(
        height: 40,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: theme.dividerColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildTabItem(
                index: 0,
                title: 'Added (${_controller.totalAddedItems.value})',
                icon: Remix.checkbox_circle_line,
                isActive: _activeTabIndex.value == 0,
              ),
            ),
            Expanded(
              child: _buildTabItem(
                index: 1,
                title: AppHelper.translate("browse_bank"),
                icon: Remix.folder_open_line,
                isActive: _activeTabIndex.value == 1,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildTabItem({required int index, required String title, required IconData icon, required bool isActive}) {
    final theme = Theme.of(context);
    final Color activeColor = _primarySoft;
    final Color inactiveColor = theme.colorScheme.onSurface.withOpacity(0.5);

    return InkWell(
      onTap: () {
        _activeTabIndex.value = index;
        _searchCtrl.clear();
        _controller.searchQuery.value = '';
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? theme.cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 1))] : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? activeColor : inactiveColor),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactSearchBar() {
    final theme = Theme.of(context);
    return SizedBox(
      height: 38,
      child: TextField(
        controller: _searchCtrl,
        onChanged: _onSearchTextChanged,
        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: _activeTabIndex.value == 0 ? "Search added questions..." : "Search folders or questions...",
          hintStyle: TextStyle(color: theme.disabledColor, fontSize: 12),
          prefixIcon: Icon(Remix.search_line, size: 16, color: theme.disabledColor),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  iconSize: 14,
                  splashRadius: 20,
                  onPressed: () {
                    _searchCtrl.clear();
                    _controller.searchQuery.value = '';
                    _debounceTimer?.cancel();
                    if (_activeTabIndex.value == 1) {
                      _controller.refreshDirectory();
                    } else {
                      _controller.updateDisplayQuestions();
                    }
                  },
                  icon: Icon(Remix.close_circle_fill, color: theme.disabledColor),
                )
              : null,
          filled: true,
          fillColor: theme.scaffoldBackgroundColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildBreadcrumbs() {
    final greyColor = Colors.grey.shade400;

    return Obx(() {
      List<Widget> trails = [];
      trails.add(
        InkWell(
          onTap: () => _controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _controller.breadcrumbs.isEmpty ? _primarySoft.withOpacity(0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.folder_2_fill, size: 12, color: _primarySoft),
                const SizedBox(width: 4),
                Text(
                  'Root',
                  style: TextStyle(fontWeight: FontWeight.w600, color: _primarySoft, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      );

      for (int i = 0; i < _controller.breadcrumbs.length; i++) {
        bool isLast = i == _controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(Remix.arrow_right_s_line, size: 12, color: greyColor),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => _controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isLast ? _primarySoft.withOpacity(0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _controller.breadcrumbs[i].title ?? 'Unknown',
                style: TextStyle(
                  fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
                  color: isLast ? _primarySoft : Colors.grey.shade500,
                  fontSize: 11,
                ),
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
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _dangerSoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dangerSoft.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.delete_bin_line, size: 14, color: _dangerSoft),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("remove_all_added"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _dangerSoft),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      } else if (_activeTabIndex.value == 1 && _controller.displayQuestions.isNotEmpty) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            InkWell(
              onTap: () {
                _controller.addAllDisplayedQuestions();
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _primarySoft.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.add_line, size: 14, color: _primarySoft),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("add_all_loaded"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primarySoft),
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
      return _buildEmptyState(icon: Remix.inbox_line, title: "No Questions Added", subtitle: "Switch to browse bank to add some.");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MasonryGridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 80),
          crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          itemCount: _controller.displayAddedQuestions.length,
          itemBuilder: (context, index) {
            final question = _controller.displayAddedQuestions[index];
            final groupName = _controller.getGroupName(question.groupId);

            return _SelectableQuestionCardWidget(
              question: question,
              index: index,
              isAdded: _controller.addedQuestionIds.contains(question.id),
              primaryColor: _primarySoft,
              groupName: groupName, // Pass group name untuk ditampilkan di tab Added
              onToggleAdd: () => _controller.toggleQuestionSelection(question),
              onTap: () => _showQuestionDetailsBottomSheet(context, question),
            );
          },
        ),
        if (_controller.hasMoreAddedPages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: DynamicButton(
                onTap: () => _controller.loadMoreAddedQuestions(),
                builder: (isHovered) => Text(
                  AppHelper.translate("load_more"),
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                minimumSize: const Size(100, 36),
                backgroundColor: _primarySoft,
                hoverColor: _primarySoft.withOpacity(0.8),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBrowseContent() {
    final theme = Theme.of(context);

    if (_controller.isLoading.value && _controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty) {
      return const SizedBox(height: 150, child: Center(child: LoadingAnimationWidget()));
    }

    if (_controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty && _controller.searchQuery.value.isEmpty) {
      return _buildEmptyState(icon: Remix.folder_open_line, title: AppHelper.translate("empty_folder"), subtitle: "There are no questions here.");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_controller.currentGroups.isNotEmpty) ...[
          Text(
            "Folders",
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 12),
          MasonryGridView.count(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: ResponsiveBuilder.isMobile(context) ? 2 : 4,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            itemCount: _controller.currentGroups.length,
            itemBuilder: (context, index) {
              final group = _controller.currentGroups[index];
              return _SelectableFolderCardWidget(
                group: group,
                primaryColor: _primarySoft,
                onTap: () => _controller.enterGroup(group),
              );
            },
          ),
          const SizedBox(height: 24),
        ],

        if (_controller.displayQuestions.isNotEmpty) ...[
          Text(
            AppHelper.translate("questions_label"),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 12),
          MasonryGridView.count(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 80),
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            itemCount: _controller.displayQuestions.length,
            itemBuilder: (context, index) {
              final question = _controller.displayQuestions[index];
              return _SelectableQuestionCardWidget(
                question: question,
                index: index,
                isAdded: _controller.addedQuestionIds.contains(question.id),
                primaryColor: _primarySoft,
                onToggleAdd: () => _controller.toggleQuestionSelection(question),
                onTap: () => _showQuestionDetailsBottomSheet(context, question),
              );
            },
          ),
        ],

        if (_controller.searchQuery.value.isNotEmpty && _controller.displayQuestions.isEmpty && _controller.currentGroups.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40.0),
              child: Text(AppHelper.translate("no_matches_found"), style: TextStyle(color: theme.disabledColor, fontSize: 13)),
            ),
          ),

        if (_controller.hasMorePages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: DynamicButton(
                onTap: () => _controller.loadMore(),
                builder: (isHovered) => Text(
                  AppHelper.translate("load_more"),
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                minimumSize: const Size(100, 36),
                backgroundColor: _primarySoft,
                hoverColor: _primarySoft.withOpacity(0.8),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle}) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
            child: Icon(icon, size: 48, color: _primarySoft.withOpacity(0.4)),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface.withOpacity(0.8)),
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: TextStyle(color: theme.disabledColor, fontSize: 13)),
        ],
      ),
    );
  }

  // --- DETAIL BOTTOM SHEET ---
  void _showQuestionDetailsBottomSheet(BuildContext context, QuestionModel item) {
    final theme = Theme.of(context);
    final greyShade600 = Colors.grey.shade600;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 24),
          decoration: BoxDecoration(
            color: theme.cardColor,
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
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question Detail',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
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
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: greyShade600),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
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
                                  color: isCorrect ? _successSoft.withOpacity(0.05) : theme.cardColor,
                                  border: Border.all(color: isCorrect ? _successSoft.withOpacity(0.4) : Colors.transparent),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$letter.',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: isCorrect ? _successSoft : theme.disabledColor, fontSize: 13),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: MarkdownBody(
                                        data: opt.text ?? '',
                                        styleSheet: MarkdownStyleSheet(
                                          p: TextStyle(fontSize: 14, height: 1.5, color: isCorrect ? Colors.green.shade800 : theme.colorScheme.onSurface),
                                        ),
                                        builders: {'latex': LatexElementBuilder()},
                                        extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
                                      ),
                                    ),
                                    if (isCorrect) ...[const SizedBox(width: 10), Icon(Remix.checkbox_circle_fill, color: _successSoft, size: 18)],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],

                      if (item.explanation != null && item.explanation!.trim().isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          AppHelper.translate("explanation_label"),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: greyShade600),
                        ),
                        const SizedBox(height: 8),
                        Text(item.explanation!, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface, height: 1.5)),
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
}

// =========================================================================
// CUSTOM WIDGETS
// =========================================================================

class _SelectableFolderCardWidget extends StatefulWidget {
  final QuestionGroupModel group;
  final Color primaryColor;
  final VoidCallback onTap;

  const _SelectableFolderCardWidget({
    required this.group,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  State<_SelectableFolderCardWidget> createState() => _SelectableFolderCardWidgetState();
}

class _SelectableFolderCardWidgetState extends State<_SelectableFolderCardWidget> {
  bool isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isHovered ? widget.primaryColor.withOpacity(0.4) : theme.dividerColor.withOpacity(0.06)),
            boxShadow: isHovered ? [BoxShadow(color: widget.primaryColor.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))] : [BoxShadow(color: theme.shadowColor.withOpacity(0.01), blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: widget.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.folder_2_fill, color: widget.primaryColor, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                widget.group.title ?? 'Untitled',
                style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface, fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 4),
              Text(
                widget.group.authorName ?? 'Unknown',
                style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.left,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectableQuestionCardWidget extends StatefulWidget {
  final QuestionModel question;
  final int index;
  final bool isAdded;
  final Color primaryColor;
  final String? groupName; // Ditambahkan untuk folder tag support seperti pada original Online Exam
  final VoidCallback onToggleAdd;
  final VoidCallback onTap;

  const _SelectableQuestionCardWidget({
    required this.question,
    required this.index,
    required this.isAdded,
    required this.primaryColor,
    this.groupName,
    required this.onToggleAdd,
    required this.onTap,
  });

  @override
  State<_SelectableQuestionCardWidget> createState() => _SelectableQuestionCardWidgetState();
}

class _SelectableQuestionCardWidgetState extends State<_SelectableQuestionCardWidget> {
  bool isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warningColor = const Color(0xFFF6C23E);
    final dangerColor = const Color(0xFFE56A63);

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: widget.isAdded ? widget.primaryColor.withOpacity(0.02) : theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isAdded ? widget.primaryColor.withOpacity(0.5) : (isHovered ? widget.primaryColor.withOpacity(0.3) : theme.dividerColor.withOpacity(0.06)),
              width: 1,
            ),
            boxShadow: isHovered || widget.isAdded ? [BoxShadow(color: widget.primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))] : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            '#${widget.index + 1}',
                            style: TextStyle(fontSize: 11, color: widget.primaryColor, fontWeight: FontWeight.bold),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                          ),
                          child: Text(
                            QuestionModel.questionTypeText(widget.question.questionType) ?? '',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.disabledColor),
                          ),
                        ),
                        if (widget.groupName != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.dividerColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: theme.dividerColor.withOpacity(0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Remix.folder_2_line, size: 10, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    widget.groupName!,
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.7)),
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
                  InkWell(
                    onTap: widget.onToggleAdd,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: widget.isAdded ? dangerColor.withOpacity(0.08) : widget.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: widget.isAdded ? dangerColor.withOpacity(0.2) : widget.primaryColor.withOpacity(0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(widget.isAdded ? Remix.delete_bin_4_line : Remix.add_line, size: 14, color: widget.isAdded ? dangerColor : widget.primaryColor),
                          const SizedBox(width: 6),
                          Text(
                            widget.isAdded ? "Remove" : "Add",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: widget.isAdded ? dangerColor : widget.primaryColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Question Content
              ViewQuestionContent(question: widget.question),

              const SizedBox(height: 14),
              Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: warningColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.medal_line, size: 12, color: warningColor),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.question.mark} Marks',
                          style: TextStyle(fontSize: 10, color: warningColor.withOpacity(0.9), fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  Icon(Remix.arrow_right_s_line, size: 16, color: theme.disabledColor.withOpacity(0.5)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
