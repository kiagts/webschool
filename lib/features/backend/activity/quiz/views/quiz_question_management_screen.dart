import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/question/views/ai_question_creation_screen.dart';
import 'package:skulhub/features/backend/question/views/question_form_screen.dart';
import 'package:skulhub/features/backend/question/views/question_import_screen.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';

import '../controllers/quiz_question_management_controller.dart';

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  final Color backgroundColor;

  _StickyHeaderDelegate({
    required this.child,
    required this.height,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: backgroundColor, child: child);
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

class QuizQuestionManagementScreen extends StatefulWidget {
  final StudyProgram program;
  final List<dynamic> questions;
  final void Function(List<dynamic> updatedQuestionIds) onSave;

  const QuizQuestionManagementScreen({
    super.key,
    required this.program,
    required this.questions,
    required this.onSave,
  });

  @override
  State<QuizQuestionManagementScreen> createState() => _QuizQuestionManagementScreenState();
}

class _QuizQuestionManagementScreenState extends State<QuizQuestionManagementScreen> {
  late final String _controllerTag;
  late QuizQuestionManagementController _controller;
  late TextEditingController _searchCtrl;
  final UserModel? user = Get.find<UserController>().userData.value;

  final RxInt _activeTabIndex = 0.obs;
  final RxBool _isGridMode = true.obs;
  final RxBool _hasSearchText = false.obs;

  // --- MODERN MINIMALIST PALETTE (Senada dengan QuestionListScreen) ---
  static const Color _primarySoft = Color(0xFF4F46E5); // Indigo
  static const Color _successSoft = Color(0xFF10B981); // Emerald
  static const Color _dangerSoft = Color(0xFFF43F5E); // Rose
  static const Color _warningSoft = Color(0xFFF59E0B); // Amber
  static const Color _infoSoft = Color(0xFF3B82F6); // Blue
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
    _controllerTag = 'quiz_question_management_${widget.questions.hashCode}_${DateTime.now().microsecondsSinceEpoch}';
    _controller = Get.put(
      QuizQuestionManagementController(context: context),
      tag: _controllerTag,
    );
    _controller.initializeQuestions(widget.questions);
    _searchCtrl = TextEditingController();
    _searchCtrl.addListener(() {
      final text = _searchCtrl.text;
      if (_hasSearchText.value != text.isNotEmpty) {
        _hasSearchText.value = text.isNotEmpty;
      }
      if (_controller.searchQuery.value != text) {
        _controller.searchQuery.value = text;
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuizQuestionManagementController>(tag: _controllerTag)) {
        Get.delete<QuizQuestionManagementController>(tag: _controllerTag, force: true);
      }
    });
    super.dispose();
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _controller.searchQuery.value = '';
    _controller.updateDisplayQuestions();
    _controller.updateDisplayAddedQuestions();
  }

  // --- QUICK CREATE NAVIGATION (Tanpa Bolak-Balik ke Bank Soal) ---
  Future<void> _openCreateManualQuestion() async {
    final result = await AppRoutes.pushGlobalScreen(
      child: QuestionFormScreen(initialGroup: _controller.currentActiveGroup),
    );
    if (result != null) {
      if (result is QuestionModel) {
        _controller.addQuestion(result);
      }
      await _controller.refreshDirectory();
    }
  }

  Future<void> _openImportQuestions() async {
    final result = await AppRoutes.pushGlobalScreen(
      child: QuestionImportScreen(initialGroup: _controller.currentActiveGroup),
    );
    if (result != null) {
      await _controller.refreshDirectory();
    }
  }

  Future<void> _openAiQuestionCreation() async {
    final result = await AppRoutes.pushGlobalScreen(
      child: AiQuestionCreationScreen(initialGroup: _controller.currentActiveGroup),
    );
    if (result != null) {
      await _controller.refreshDirectory();
    }
  }

  Future<void> _showCreateFolderDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate("new_folder"),
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: _textPrimary),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            controller: nameCtrl,
            autofocus: true,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate("folder_name"),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("cancel"),
              style: TextStyle(color: _textSecondary, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
          DynamicButton(
            backgroundColor: _primarySoft,
            borderRadius: BorderRadius.circular(9),
            onTap: () {
              final title = nameCtrl.text.trim();
              if (title.isEmpty) return;
              _controller.createGroup(title);
              Navigator.pop(dialogCtx);
            },
            builder: (_) => Text(
              AppHelper.translate("create_label"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _cardBg,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(EvaIcons.arrowBack, color: _textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("manage_quiz_questions"),
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _textPrimary),
            ),
            Obx(() {
              final totalMarks = _controller.addedQuestions.fold<double>(0, (s, q) => s + (q.mark ?? 1.0));
              return Text(
                '${_controller.totalAddedItems.value} soal dipilih • ${totalMarks.toStringAsFixed(totalMarks.truncateToDouble() == totalMarks ? 0 : 1)} ${AppHelper.translate("pts_short")}',
                style: TextStyle(fontSize: 10.5, color: _textSecondary),
              );
            }),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: SizedBox(
              height: 34,
              child: DynamicButton(
                onTap: () {
                  widget.onSave(_controller.addedQuestionIds.toList());
                  Navigator.pop(context);
                },
                backgroundColor: _primarySoft,
                hoverColor: _primarySoft.withOpacity(0.9),
                borderRadius: BorderRadius.circular(9),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                builder: (_) => Text(
                  AppHelper.translate('save').toTitleCase(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Container(
            margin: EdgeInsets.fromLTRB(isDesktop ? 20 : 0, isDesktop ? 12 : 0, isDesktop ? 20 : 0, 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: isDesktop ? Border.all(color: _borderColor) : null,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // 1. STICKY TABS + SEARCH + TYPE FILTER
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _StickyHeaderDelegate(
                      height: 140,
                      backgroundColor: _cardBg,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(isMobile ? 14 : 22, 12, isMobile ? 14 : 22, 8),
                        child: Column(
                          children: [
                            _buildCompactTabs(),
                            const SizedBox(height: 10),
                            _buildSearchAndLayoutRow(isMobile),
                            const SizedBox(height: 8),
                            _buildTypeFilterRow(),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 2. DIRECTORY OVERVIEW, QUICK CREATE & BATCH ACTIONS
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 14 : 22, 4, isMobile ? 14 : 22, 10),
                      child: Obx(() {
                        if (_activeTabIndex.value == 1) {
                          return _buildDirectoryAndCreateBar(isMobile);
                        }
                        return _buildAddedTabActionBar();
                      }),
                    ),
                  ),

                  // 3. MAIN CONTENT
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 14 : 22, 4, isMobile ? 14 : 22, 48),
                    sliver: SliverToBoxAdapter(
                      child: Obx(() {
                        if (_activeTabIndex.value == 0) {
                          return _buildAddedQuestionsContent(isMobile);
                        }
                        return _buildBrowseContent(isMobile);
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

  // --- UI HEADER COMPONENTS ---

  Widget _buildCompactTabs() {
    return Obx(() {
      return Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildTabItem(
                index: 0,
                title: AppHelper.translate("added_count", args: [_controller.totalAddedItems.value.toString()]),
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

  Widget _buildTabItem({
    required int index,
    required String title,
    required IconData icon,
    required bool isActive,
  }) {
    return InkWell(
      onTap: () {
        _activeTabIndex.value = index;
        _clearSearch();
      },
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14.5, color: isActive ? Colors.white : _textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? Colors.white : _textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndLayoutRow(bool isMobile) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 34,
            child: Obx(() {
              final isBrowse = _activeTabIndex.value == 1;
              return TextField(
                controller: _searchCtrl,
                style: TextStyle(fontSize: 11.5, color: _textPrimary),
                decoration: InputDecoration(
                  hintText: isBrowse ? AppHelper.translate("search_folders_questions") : AppHelper.translate("search_added_questions"),
                  hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                  prefixIcon: Icon(Remix.search_line, size: 14, color: _textSecondary),
                  suffixIcon: Obx(() {
                    if (!_hasSearchText.value) return const SizedBox.shrink();
                    return IconButton(
                      padding: EdgeInsets.zero,
                      icon: Icon(Remix.close_circle_fill, size: 14, color: _textSecondary),
                      onPressed: _clearSearch,
                    );
                  }),
                  filled: true,
                  fillColor: _scaffoldBg,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        Obx(() {
          final isGrid = _isGridMode.value;
          return Container(
            height: 34,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildViewPill(
                  icon: Remix.grid_fill,
                  label: AppHelper.translate('grid_view_short'),
                  active: isGrid,
                  isMobile: isMobile,
                  onTap: () => _isGridMode.value = true,
                ),
                _buildViewPill(
                  icon: Remix.list_check_2,
                  label: AppHelper.translate('list_view_short'),
                  active: !isGrid,
                  isMobile: isMobile,
                  onTap: () => _isGridMode.value = false,
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildViewPill({
    required IconData icon,
    required String label,
    required bool active,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 7 : 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: active ? Colors.white : _textSecondary),
            if (!isMobile) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  color: active ? Colors.white : _textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTypeFilterRow() {
    return Obx(() {
      final source = _activeTabIndex.value == 0 ? _controller.addedQuestions : _controller.availableQuestions;
      int singleCount = 0;
      int multiCount = 0;
      int subjCount = 0;
      for (final q in source) {
        if (q.questionType == QuestionType.mcqSingleAnswer) {
          singleCount++;
        } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
          multiCount++;
        } else if (q.questionType == QuestionType.subjective) {
          subjCount++;
        }
      }
      final active = _controller.selectedTypeFilter.value;

      return SizedBox(
        height: 26,
        child: ListView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          children: [
            _buildTypePill(
              label: AppHelper.translate('all'),
              count: source.length,
              active: active == 'all',
              color: _primarySoft,
              onTap: () => _controller.setTypeFilter('all'),
            ),
            const SizedBox(width: 6),
            _buildTypePill(
              label: AppHelper.translate('mcq_single_short'),
              count: singleCount,
              active: active == 'single',
              color: _infoSoft,
              onTap: () => _controller.setTypeFilter(active == 'single' ? 'all' : 'single'),
            ),
            const SizedBox(width: 6),
            _buildTypePill(
              label: AppHelper.translate('mcq_multiple_short'),
              count: multiCount,
              active: active == 'multiple',
              color: _orangeSoft,
              onTap: () => _controller.setTypeFilter(active == 'multiple' ? 'all' : 'multiple'),
            ),
            const SizedBox(width: 6),
            _buildTypePill(
              label: AppHelper.translate('subjective_short'),
              count: subjCount,
              active: active == 'subjective',
              color: _successSoft,
              onTap: () => _controller.setTypeFilter(active == 'subjective' ? 'all' : 'subjective'),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildTypePill({
    required String label,
    required int count,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
        decoration: BoxDecoration(
          color: active ? color.withOpacity(0.10) : _scaffoldBg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: active ? color.withOpacity(0.4) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                color: active ? color : _textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: active ? color : _textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // --- DIRECTORY BAR + QUICK CREATE BUTTONS (Folder, Manual, Import, AI) + ADD ALL ---

  Widget _buildDirectoryAndCreateBar(bool isMobile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              Obx(() {
                if (_controller.breadcrumbs.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => _controller.goToBreadcrumb(_controller.breadcrumbs.length - 2),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Icon(Remix.arrow_left_s_line, size: 13.5, color: _textPrimary),
                    ),
                  ),
                );
              }),
              Expanded(child: _buildBreadcrumbs()),
              Obx(() {
                if (_controller.availableQuestions.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: InkWell(
                    onTap: _controller.addAllQuestionsInCurrentFolder,
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: _primarySoft,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.checkbox_multiple_line, size: 12.5, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            isMobile ? 'Semua (${_controller.availableQuestions.length})' : 'Tambah Semua (${_controller.availableQuestions.length})',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildQuickCreateChip(
                  icon: Remix.folder_add_line,
                  label: AppHelper.translate('new_folder'),
                  color: _warningSoft,
                  onTap: _showCreateFolderDialog,
                ),
                const SizedBox(width: 6),
                _buildQuickCreateChip(
                  icon: Remix.add_line,
                  label: AppHelper.translate('add_new').toTitleCase(),
                  color: _primarySoft,
                  onTap: _openCreateManualQuestion,
                ),
                const SizedBox(width: 6),
                _buildQuickCreateChip(
                  icon: Remix.file_excel_2_line,
                  label: AppHelper.translate('import_excel'),
                  color: _successSoft,
                  onTap: _openImportQuestions,
                ),
                const SizedBox(width: 6),
                _buildQuickCreateChip(
                  icon: Remix.sparkling_2_line,
                  label: AppHelper.translate('create_with_ai'),
                  color: _infoSoft,
                  onTap: _openAiQuestionCreation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCreateChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: _textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddedTabActionBar() {
    return Obx(() {
      if (_controller.addedQuestions.isEmpty) return const SizedBox.shrink();
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${_controller.displayAddedQuestions.length} / ${_controller.addedQuestions.length} soal ditampilkan',
            style: TextStyle(fontSize: 11, color: _textSecondary),
          ),
          InkWell(
            onTap: _controller.removeAllAddedQuestions,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
              decoration: BoxDecoration(
                color: _dangerSoft.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _dangerSoft.withOpacity(0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.delete_bin_line, size: 13, color: _dangerSoft),
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate("remove_all_added"),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _dangerSoft),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildBreadcrumbs() {
    return Obx(() {
      final List<Widget> trails = [];
      final bool isRoot = _controller.breadcrumbs.isEmpty;

      trails.add(
        InkWell(
          onTap: () => _controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(7),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
            decoration: BoxDecoration(
              color: isRoot ? _primarySoft.withOpacity(0.10) : _cardBg,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: isRoot ? _primarySoft.withOpacity(0.3) : _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.home_4_line, size: 11.5, color: isRoot ? _primarySoft : _textSecondary),
                const SizedBox(width: 4),
                Text(
                  AppHelper.translate('root'),
                  style: TextStyle(
                    fontWeight: isRoot ? FontWeight.w600 : FontWeight.w400,
                    color: isRoot ? _primarySoft : _textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      for (int i = 0; i < _controller.breadcrumbs.length; i++) {
        final bool isLast = i == _controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.5),
            child: Icon(Remix.arrow_right_s_line, size: 12.5, color: _textSecondary),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => _controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(7),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
              decoration: BoxDecoration(
                color: isLast ? _primarySoft.withOpacity(0.10) : _cardBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: isLast ? _primarySoft.withOpacity(0.3) : _borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.folder_2_fill, size: 11.5, color: isLast ? _primarySoft : _warningSoft),
                  const SizedBox(width: 4.5),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      _controller.breadcrumbs[i].title ?? AppHelper.translate('untitled'),
                      style: TextStyle(
                        fontWeight: isLast ? FontWeight.w600 : FontWeight.w400,
                        color: isLast ? _primarySoft : _textPrimary,
                        fontSize: 10.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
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

  // --- CONTENT BUILDERS ---

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4.5),
          decoration: BoxDecoration(color: color.withOpacity(0.10), borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, size: 13, color: color),
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: _textPrimary),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            '$count',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildAddedQuestionsContent(bool isMobile) {
    if (_controller.isLoading.value && _controller.displayAddedQuestions.isEmpty) {
      return const SizedBox(height: 160, child: Center(child: LoadingAnimationWidget()));
    }

    if (_controller.displayAddedQuestions.isEmpty) {
      return _buildEmptyState(
        icon: Remix.inbox_line,
        title: AppHelper.translate("no_questions_added"),
        subtitle: AppHelper.translate("switch_to_browse_bank"),
      );
    }

    final int cols = isMobile ? 1 : (_isGridMode.value ? 2 : 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MasonryGridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 12,
          itemCount: _controller.displayAddedQuestions.length,
          itemBuilder: (context, index) {
            final question = _controller.displayAddedQuestions[index];
            return _QuizSelectableQuestionCard(
              question: question,
              index: index,
              addedIdsRx: _controller.addedQuestionIds,
              groupName: _controller.getGroupName(question.groupId),
              cardBg: _cardBg,
              scaffoldBg: _scaffoldBg,
              borderColor: _borderColor,
              textPrimary: _textPrimary,
              textSecondary: _textSecondary,
              onToggleAdd: () => _controller.toggleQuestionSelection(question),
              onTap: () => _showQuestionDetailsBottomSheet(context, question, index),
            );
          },
        ),
        if (_controller.hasMoreAddedPages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: DynamicButton(
                onTap: _controller.loadMoreAddedQuestions,
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(9),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                builder: (_) => Text(
                  AppHelper.translate("load_more"),
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBrowseContent(bool isMobile) {
    if (_controller.isLoading.value && _controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty) {
      return const SizedBox(height: 160, child: Center(child: LoadingAnimationWidget()));
    }

    if (_controller.currentGroups.isEmpty && _controller.displayQuestions.isEmpty && _controller.searchQuery.value.isEmpty) {
      return _buildEmptyState(
        icon: Remix.folder_open_line,
        title: AppHelper.translate("empty_folder"),
        subtitle: AppHelper.translate("no_questions_subfolders"),
        showCreateButtons: true,
      );
    }

    final int folderCols = _isGridMode.value ? (isMobile ? 2 : 4) : 1;
    final int questionCols = isMobile ? 1 : (_isGridMode.value ? 2 : 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_controller.currentGroups.isNotEmpty) ...[
          _buildSectionHeader(
            title: AppHelper.translate("folders"),
            count: _controller.currentGroups.length,
            icon: Remix.folder_2_line,
            color: _warningSoft,
          ),
          const SizedBox(height: 10),
          MasonryGridView.count(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: folderCols,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            itemCount: _controller.currentGroups.length,
            itemBuilder: (context, index) {
              final group = _controller.currentGroups[index];
              return _QuizSelectableFolderCard(
                group: group,
                isGridMode: folderCols > 1,
                isDark: _isDark,
                scaffoldBg: _scaffoldBg,
                borderColor: _borderColor,
                textPrimary: _textPrimary,
                textSecondary: _textSecondary,
                isAddingFolderRx: _controller.isAddingFolder,
                onTap: () => _controller.enterGroup(group),
                onAddAllInFolder: () => _controller.addAllQuestionsFromFolder(group),
              );
            },
          ),
          const SizedBox(height: 20),
        ],

        if (_controller.displayQuestions.isNotEmpty) ...[
          _buildSectionHeader(
            title: AppHelper.translate("questions"),
            count: _controller.displayQuestions.length,
            icon: Remix.file_list_3_line,
            color: _primarySoft,
          ),
          const SizedBox(height: 10),
          MasonryGridView.count(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: questionCols,
            mainAxisSpacing: 10,
            crossAxisSpacing: 12,
            itemCount: _controller.displayQuestions.length,
            itemBuilder: (context, index) {
              final question = _controller.displayQuestions[index];
              return _QuizSelectableQuestionCard(
                question: question,
                index: index,
                addedIdsRx: _controller.addedQuestionIds,
                cardBg: _cardBg,
                scaffoldBg: _scaffoldBg,
                borderColor: _borderColor,
                textPrimary: _textPrimary,
                textSecondary: _textSecondary,
                onToggleAdd: () => _controller.toggleQuestionSelection(question),
                onTap: () => _showQuestionDetailsBottomSheet(context, question, index),
              );
            },
          ),
        ],

        if (_controller.searchQuery.value.isNotEmpty && _controller.displayQuestions.isEmpty && _controller.currentGroups.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 44),
              child: Text(
                AppHelper.translate("no_matches_found"),
                style: TextStyle(color: _textSecondary, fontSize: 12.5),
              ),
            ),
          ),

        if (_controller.hasMorePages.value)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: DynamicButton(
                onTap: _controller.loadMore,
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(9),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                builder: (_) => Text(
                  AppHelper.translate("load_more"),
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    bool showCreateButtons = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      width: double.infinity,
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.08), shape: BoxShape.circle),
            child: Icon(icon, size: 30, color: _primarySoft),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 11.5),
          ),
          if (showCreateButtons) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildQuickCreateChip(
                  icon: Remix.folder_add_line,
                  label: AppHelper.translate('new_folder'),
                  color: _warningSoft,
                  onTap: _showCreateFolderDialog,
                ),
                _buildQuickCreateChip(
                  icon: Remix.add_line,
                  label: AppHelper.translate('add_new').toTitleCase(),
                  color: _primarySoft,
                  onTap: _openCreateManualQuestion,
                ),
                _buildQuickCreateChip(
                  icon: Remix.file_excel_2_line,
                  label: AppHelper.translate('import_excel'),
                  color: _successSoft,
                  onTap: _openImportQuestions,
                ),
                _buildQuickCreateChip(
                  icon: Remix.sparkling_2_line,
                  label: AppHelper.translate('create_with_ai'),
                  color: _infoSoft,
                  onTap: _openAiQuestionCreation,
                ),
              ],
            ),
          ],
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
      builder: (ctx) {
        return SafeArea(
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 14, bottom: 14),
                    decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: _primarySoft.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '#${index + 1}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _primarySoft),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          QuestionModel.questionTypeText(item.questionType) ?? AppHelper.translate('question_detail'),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
                        decoration: BoxDecoration(
                          color: _warningSoft.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _warningSoft.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.medal_line, size: 12.5, color: _warningSoft),
                            const SizedBox(width: 4),
                            Text(
                              '${item.mark ?? 1} ${AppHelper.translate("pts_short")}',
                              style: const TextStyle(fontSize: 10.5, color: _warningSoft, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: _borderColor),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: _borderColor),
                          ),
                          child: ViewQuestionContent(question: item),
                        ),
                        if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                          const SizedBox(height: 16),
                          Text(
                            AppHelper.translate("options"),
                            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: _textSecondary),
                          ),
                          const SizedBox(height: 8),
                          ...(item.mcqOptions ?? []).asMap().entries.map((entry) {
                            final opt = entry.value;
                            final isCorrect = item.mcqAnswers?.contains(opt.id) ?? false;
                            final letter = String.fromCharCode(65 + (entry.key % 26));
                            return Container(
                              margin: const EdgeInsets.only(bottom: 7),
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                              decoration: BoxDecoration(
                                color: isCorrect ? _successSoft.withOpacity(0.08) : _scaffoldBg,
                                border: Border.all(
                                  color: isCorrect ? _successSoft.withOpacity(0.4) : _borderColor,
                                ),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 21,
                                    height: 21,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isCorrect ? _successSoft : _cardBg,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: isCorrect ? _successSoft : _borderColor),
                                    ),
                                    child: Text(
                                      letter,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: isCorrect ? Colors.white : _textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: MarkdownBody(
                                      data: QuillHelper.sanitizeMarkdownAndLatex(opt.text ?? ''),
                                      styleSheet: MarkdownStyleSheet(
                                        p: TextStyle(fontSize: 12.5, color: _textPrimary),
                                      ),
                                      builders: {'latex': LatexElementBuilder()},
                                      extensionSet: md.ExtensionSet(
                                        [...md.ExtensionSet.gitHubFlavored.blockSyntaxes, LatexBlockSyntax()],
                                        [...md.ExtensionSet.gitHubFlavored.inlineSyntaxes, LatexInlineSyntax()],
                                      ),
                                    ),
                                  ),
                                  if (isCorrect) const Icon(Remix.checkbox_circle_fill, color: _successSoft, size: 16),
                                ],
                              ),
                            );
                          }),
                        ],
                        if (item.explanation != null && item.explanation!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            AppHelper.translate("explanation_label"),
                            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: _textSecondary),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: _primarySoft.withOpacity(0.18)),
                            ),
                            child: MarkdownBody(
                              data: QuillHelper.sanitizeMarkdownAndLatex(item.explanation!),
                              styleSheet: MarkdownStyleSheet(
                                p: TextStyle(fontSize: 12, height: 1.45, color: _textPrimary),
                              ),
                              builders: {'latex': LatexElementBuilder()},
                              extensionSet: md.ExtensionSet(
                                [...md.ExtensionSet.gitHubFlavored.blockSyntaxes, LatexBlockSyntax()],
                                [...md.ExtensionSet.gitHubFlavored.inlineSyntaxes, LatexInlineSyntax()],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =========================================================================
// MODERN MINIMALIST FOLDER & QUESTION CARDS (Senada dengan QuestionListScreen)
// =========================================================================

class _QuizFolderPalette {
  final Color bg;
  final Color border;
  final Color icon;
  const _QuizFolderPalette({required this.bg, required this.border, required this.icon});
}

const List<_QuizFolderPalette> _quizFolderPalettes = [
  _QuizFolderPalette(bg: Color(0xFFFFFBEB), border: Color(0xFFFDE68A), icon: Color(0xFFD97706)),
  _QuizFolderPalette(bg: Color(0xFFEEF2FF), border: Color(0xFFC7D2FE), icon: Color(0xFF4F46E5)),
  _QuizFolderPalette(bg: Color(0xFFECFDF5), border: Color(0xFFA7F3D0), icon: Color(0xFF059669)),
  _QuizFolderPalette(bg: Color(0xFFF0F9FF), border: Color(0xFFBAE6FD), icon: Color(0xFF0284C7)),
  _QuizFolderPalette(bg: Color(0xFFFAF5FF), border: Color(0xFFE9D5FF), icon: Color(0xFF9333EA)),
  _QuizFolderPalette(bg: Color(0xFFFFF1F2), border: Color(0xFFFECDD3), icon: Color(0xFFE11D48)),
];

class _QuizSelectableFolderCard extends StatelessWidget {
  final QuestionGroupModel group;
  final bool isGridMode;
  final bool isDark;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final RxBool isAddingFolderRx;
  final VoidCallback onTap;
  final VoidCallback onAddAllInFolder;

  const _QuizSelectableFolderCard({
    required this.group,
    required this.isGridMode,
    required this.isDark,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.isAddingFolderRx,
    required this.onTap,
    required this.onAddAllInFolder,
  });

  _QuizFolderPalette get _palette {
    final key = group.title ?? group.id;
    return _quizFolderPalettes[key.hashCode.abs() % _quizFolderPalettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette;

    return Material(
      color: scaffoldBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: isDark ? palette.icon.withOpacity(0.10) : palette.bg.withOpacity(0.55),
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 11, vertical: isGridMode ? 11 : 9),
          child: isGridMode ? _buildGrid(palette) : _buildList(palette),
        ),
      ),
    );
  }

  Widget _buildAddAllPill() {
    return Obx(() {
      final busy = isAddingFolderRx.value;
      return Tooltip(
        message: 'Tambah semua soal dalam folder ini',
        child: InkWell(
          onTap: busy ? null : onAddAllInFolder,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF4F46E5).withOpacity(0.10),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: const Color(0xFF4F46E5).withOpacity(0.30)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  busy ? Remix.loader_4_line : Remix.add_circle_line,
                  size: 12,
                  color: const Color(0xFF4F46E5),
                ),
                const SizedBox(width: 3.5),
                const Text(
                  'Semua',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF4F46E5)),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildGrid(_QuizFolderPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(7.5),
              decoration: BoxDecoration(
                color: isDark ? palette.icon.withOpacity(0.15) : palette.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? palette.icon.withOpacity(0.28) : palette.border.withOpacity(0.65),
                ),
              ),
              child: Icon(Remix.folder_2_fill, color: palette.icon, size: 17),
            ),
            _buildAddAllPill(),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          group.title ?? AppHelper.translate('untitled'),
          style: TextStyle(fontWeight: FontWeight.w500, color: textPrimary, fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(Remix.user_3_line, size: 10, color: textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                group.authorName ?? AppHelper.translate('admin_label'),
                style: TextStyle(fontSize: 10, color: textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildList(_QuizFolderPalette palette) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7.5),
          decoration: BoxDecoration(
            color: isDark ? palette.icon.withOpacity(0.15) : palette.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? palette.icon.withOpacity(0.28) : palette.border.withOpacity(0.65),
            ),
          ),
          child: Icon(Remix.folder_2_fill, color: palette.icon, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                group.title ?? AppHelper.translate('untitled'),
                style: TextStyle(fontWeight: FontWeight.w500, color: textPrimary, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                group.authorName ?? AppHelper.translate('admin_label'),
                style: TextStyle(fontSize: 10, color: textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        _buildAddAllPill(),
      ],
    );
  }
}

class _QuizSelectableQuestionCard extends StatelessWidget {
  final QuestionModel question;
  final int index;
  final RxList<String> addedIdsRx;
  final String? groupName;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback onToggleAdd;
  final VoidCallback onTap;

  static const Color _primarySoft = Color(0xFF4F46E5);
  static const Color _successSoft = Color(0xFF10B981);
  static const Color _warningSoft = Color(0xFFF59E0B);
  static const Color _orangeSoft = Color(0xFFF97316);

  const _QuizSelectableQuestionCard({
    required this.question,
    required this.index,
    required this.addedIdsRx,
    this.groupName,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.onToggleAdd,
    required this.onTap,
  });

  Color get _typeColor {
    switch (question.questionType) {
      case QuestionType.mcqMultipleAnswer:
        return _orangeSoft;
      case QuestionType.subjective:
        return _successSoft;
      default:
        return _primarySoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int optionCount = question.mcqOptions?.length ?? 0;

    final Widget staticBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 9),
        RepaintBoundary(child: ViewQuestionContent(question: question)),
        const SizedBox(height: 10),
        Divider(height: 1, color: borderColor),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          children: [
            _badge(Remix.medal_line, '${question.mark ?? 1} ${AppHelper.translate("pts_short")}', _warningSoft),
            if (question.timer != null) _badge(Remix.time_line, AppHelper.translate('seconds_short', args: [question.timer.toString()]), _primarySoft),
            if (optionCount > 0) _badge(Remix.list_check, AppHelper.translate('options_count_badge', args: [optionCount.toString()]), _successSoft),
            if (groupName != null && groupName!.isNotEmpty) _badge(Remix.folder_2_line, groupName!, _warningSoft),
          ],
        ),
      ],
    );

    return Obx(() {
      final bool isAdded = addedIdsRx.contains(question.id);

      return Material(
        color: isAdded ? _primarySoft.withOpacity(0.04) : scaffoldBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: isAdded ? _primarySoft.withOpacity(0.5) : borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '#${index + 1}',
                        style: const TextStyle(fontSize: 10, color: _primarySoft, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: _typeColor.withOpacity(0.09),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _typeColor.withOpacity(0.22)),
                          ),
                          child: Text(
                            QuestionModel.questionTypeText(question.questionType) ?? '',
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w500, color: _typeColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onToggleAdd,
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: isAdded ? _successSoft : _primarySoft.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isAdded ? Remix.check_line : Remix.add_line,
                              size: 13,
                              color: isAdded ? Colors.white : _primarySoft,
                            ),
                            const SizedBox(width: 3.5),
                            Text(
                              isAdded ? 'Dipilih' : 'Tambah',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: isAdded ? Colors.white : _primarySoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                staticBody,
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: color),
          const SizedBox(width: 3.5),
          Text(label, style: TextStyle(fontSize: 9.5, color: textPrimary)),
        ],
      ),
    );
  }
}
