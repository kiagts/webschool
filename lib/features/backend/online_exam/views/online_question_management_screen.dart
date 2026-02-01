import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/components/question_group_dialog.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../controllers/online_question_management_controller.dart';

class OnlineQuestionManagementScreen extends StatefulWidget {
  final List<dynamic> questions;
  final void Function(List<dynamic> updatedQuestionIds) onSave;

  const OnlineQuestionManagementScreen({
    super.key,
    required this.questions,
    required this.onSave,
  });

  @override
  State<OnlineQuestionManagementScreen> createState() => _OnlineQuestionManagementScreenState();
}

class _OnlineQuestionManagementScreenState extends State<OnlineQuestionManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ScrollController? _scrollController;
  late OnlineQuestionManagementController _controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  final UserModel? user = Get.find<UserController>().userData.value;
  final RxInt _activeTabIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChange);
    // Initialize the specific controller for Online Exams
    _controller = Get.put(
      OnlineQuestionManagementController(context: context),
      tag: 'online_question_management_${widget.questions.hashCode}',
    );
    _controller.initializeQuestions(widget.questions);
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<OnlineQuestionManagementController>(tag: 'online_question_management_${widget.questions.hashCode}', force: true);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateScrollController();
  }

  void _updateScrollController() {
    if (ResponsiveBuilder.isMobile(context)) {
      _scrollController ??= ScrollController();
    } else {
      _scrollController?.dispose();
      _scrollController = null;
    }
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      _activeTabIndex.value = _tabController.index;
      if (_scrollController != null) {
        _scrollToSelectedTab(_tabController.index);
      }
    }
  }

  void _scrollToSelectedTab(int index) {
    if (_scrollController == null) return;
    final itemWidth = 140.0;
    final screenWidth = MediaQuery.of(context).size.width;
    final scrollOffset = (index * itemWidth) - (screenWidth / 2) + (itemWidth / 2);
    _scrollController!.animateTo(
      scrollOffset.clamp(0.0, _scrollController!.position.maxScrollExtent),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _controller.updateDisplayQuestions();
    });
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: QuestionGroupDialog(
              onGroupSelected: (group) {
                _controller.selectedQuestionGroup.value = group;
                _controller.refreshData();
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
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
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('manage_questions').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          DynamicButton(
            onTap: () {
              widget.onSave(_controller.addedQuestionIds.toList());
              Navigator.pop(context);
            },
            builder: (isHovered) => Text(
              AppHelper.translate('save').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
            ),
            minimumSize: const Size(45, 45),
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
            padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
            borderRadius: BorderRadius.circular(5),
          ),
          SizedBox(width: kSpacing),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              controller: _scrollController,
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: kSpacing / 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).canvasColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  physics: const NeverScrollableScrollPhysics(),
                  tabAlignment: TabAlignment.start,
                  labelColor: Colors.white,
                  splashBorderRadius: BorderRadius.circular(kBorderRadius),
                  indicatorSize: TabBarIndicatorSize.tab,
                  unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(kBorderRadius),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  dividerColor: Colors.transparent,
                  labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                  unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                  padding: EdgeInsets.zero,
                  tabs: [
                    SizedBox(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(EvaIcons.checkmarkCircle2Outline, size: 18),
                          const SizedBox(width: 8),
                          Obx(() => Text('${AppHelper.translate('added_questions').toTitleCase()} (${_controller.totalAddedItems.value})')),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(EvaIcons.colorPickerOutline, size: 18),
                          const SizedBox(width: 8),
                          Text(AppHelper.translate('pick_questions').toTitleCase()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                controller: _tabController,
                children: [
                  _buildAddedQuestionsTab(),
                  _buildQuestionPickerTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddedQuestionsTab() {
    return Obx(
      () => _controller.isLoading.value
          ? const SizedBox(height: 150, child: LoadingAnimationWidget())
          : _controller.displayAddedQuestions.isEmpty
          ? Center(
              child: Text(
                AppHelper.translate('no_questions_added').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.all(kSpacing),
              child: Column(
                children: [
                  StaggeredGrid.count(
                    crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
                    mainAxisSpacing: kSpacing,
                    crossAxisSpacing: kSpacing,
                    children: List.generate(
                      _controller.displayAddedQuestions.length,
                      (index) {
                        final question = _controller.displayAddedQuestions[index];
                        final group = _controller.questionGroups.firstWhereOrNull((e) => e.id == question.groupId);
                        return Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            ),
                          ),
                          padding: EdgeInsets.all(kSpacing),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.primary,
                                      borderRadius: BorderRadius.circular(kBorderRadius),
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: Colors.white),
                                    ),
                                  ),
                                  Text(
                                    QuestionModel.questionTypeText(question.questionType) ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ViewQuestionContent(question: question),
                              const SizedBox(height: 8),
                              Text(
                                '${AppHelper.translate('group').toTitleCase()}: ${group?.title ?? AppHelper.translate('unknown')}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${AppHelper.translate('mark').toTitleCase()}: ${question.mark}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: IconButton(
                                  onPressed: () => _controller.removeQuestion(question.id!),
                                  icon: Icon(Remix.delete_bin_4_line, color: Theme.of(context).colorScheme.error),
                                  iconSize: 20,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (_controller.hasMoreAddedPages.value && !_controller.isLoading.value)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: DynamicButton(
                          onTap: () => _controller.loadMoreAddedQuestions(),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _controller.isLoading.value ? Remix.loader_4_line : Remix.download_line,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: Theme.of(context).primaryColor,
                          hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildQuestionPickerTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(kSpacing),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: ResponsiveBuilder.isMobile(context) ? 180 : 240,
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
                      prefixIcon: Icon(Icons.search, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                      suffixIcon: IconButton(
                        onPressed: () {
                          _searchTextController.clear();
                          _controller.searchQuery.value = '';
                          _debounceTimer?.cancel();
                          _controller.updateDisplayQuestions();
                        },
                        icon: Icon(Icons.refresh, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                      ),
                    ),
                  ),
                ),
                Obx(
                  () => TextButton.icon(
                    onPressed: _showQuestionGroupFilterDialog,
                    iconAlignment: IconAlignment.end,
                    icon: Icon(Icons.arrow_drop_down, color: Theme.of(context).colorScheme.onSurface),
                    label: Text(
                      _controller.selectedQuestionGroup.value == null ? AppHelper.translate('select_group').toTitleCase() : _controller.selectedQuestionGroup.value!.title ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Obx(
            () => _controller.isLoading.value
                ? const SizedBox(height: 150, child: LoadingAnimationWidget())
                : _controller.selectedQuestionGroup.value == null
                ? SizedBox(
                    height: 200,
                    child: Center(
                      child: Text(
                        AppHelper.translate('please_select_group').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: StaggeredGrid.count(
                      crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
                      mainAxisSpacing: kSpacing,
                      crossAxisSpacing: kSpacing,
                      children: List.generate(
                        _controller.displayQuestions.length,
                        (index) {
                          final question = _controller.displayQuestions[index];
                          final isAdded = _controller.addedQuestionIds.contains(question.id);
                          final group = _controller.selectedQuestionGroup.value;
                          final teacher = _controller.teachers.firstWhereOrNull((element) => element.id == question.authorId);
                          return Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              ),
                            ),
                            padding: EdgeInsets.all(kSpacing),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.primary,
                                        borderRadius: BorderRadius.circular(kBorderRadius),
                                      ),
                                      child: Text(
                                        '${index + 1}',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: Colors.white),
                                      ),
                                    ),
                                    Text(
                                      QuestionModel.questionTypeText(question.questionType) ?? '',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ViewQuestionContent(question: question),
                                const SizedBox(height: 8),
                                Text(
                                  '${AppHelper.translate('group').toTitleCase()}: ${group?.title ?? AppHelper.translate('unknown')}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                ),
                                if (user?.role == 'admin') ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    '${AppHelper.translate('created_by').toTitleCase()}: ${teacher?.name ?? AppHelper.translate('unknown')}',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  '${AppHelper.translate('mark').toTitleCase()}: ${question.mark}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                ),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: DynamicButton(
                                    onTap: () => _controller.addQuestion(question),
                                    builder: (isHovered) => Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isAdded ? Remix.check_line : Remix.add_line,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          isAdded ? AppHelper.translate('added').toTitleCase() : AppHelper.translate('add').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontSize: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: isAdded ? Theme.of(context).colorScheme.onSurface.withOpacity(0.2) : Theme.of(context).primaryColor,
                                    hoverColor: isAdded ? Theme.of(context).colorScheme.onSurface.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.8),
                                    padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
                                    borderRadius: BorderRadius.circular(20),
                                    minimumSize: const Size(40, 40),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
          ),
          Obx(
            () => _controller.hasMorePages.value && !_controller.isLoading.value
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: DynamicButton(
                        onTap: () => _controller.loadMore(),
                        builder: (isHovered) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _controller.isLoading.value ? Remix.loader_4_line : Remix.download_line,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _controller.isLoading.value ? AppHelper.translate('loading').toSentenceCase() : AppHelper.translate('load_more').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        backgroundColor: Theme.of(context).primaryColor,
                        hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                      ),
                    ),
                  )
                : const SizedBox(),
          ),
        ],
      ),
    );
  }
}
