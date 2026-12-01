import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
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
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/question_list_controller.dart';
import 'ai_question_creation_screen.dart';
import 'question_form_screen.dart';
import 'question_import_screen.dart';
import 'question_share_dialog.dart';

class QuestionListScreen extends StatefulWidget {
  const QuestionListScreen({super.key});

  @override
  State<QuestionListScreen> createState() => _QuestionListScreenState();
}

class _QuestionListScreenState extends State<QuestionListScreen> {
  late QuestionListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;
  late TextEditingController _searchCtrl;
  StreamSubscription? _searchSub;
  Timer? _searchDebounce;

  // Lightweight ValueNotifiers for local UI state (Zero Full-List Rebuilds)
  final ValueNotifier<bool> _isFabVisible = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _hasSearchText = ValueNotifier<bool>(false);
  final RxString _selectedTypeFilter = 'all'.obs;
  final RxBool _isGridMode = true.obs;

  // Guard set to prevent duplicate concurrent deletes/moves on the same item
  final Set<String> _pendingActionIds = <String>{};

  // --- MODERN MINIMALIST PALETTE ---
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
    if (Get.isRegistered<QuestionListController>(tag: 'list')) {
      controller = Get.find<QuestionListController>(tag: 'list');
    } else {
      controller = Get.put(QuestionListController(context: context), tag: 'list');
    }

    _isGridMode.value = controller.folderDesktopCols.value > 1 || controller.folderMobileCols.value > 1;
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
    _hasSearchText.value = _searchCtrl.text.isNotEmpty;

    _searchCtrl.addListener(() {
      final text = _searchCtrl.text;
      final nonEmpty = text.isNotEmpty;
      if (_hasSearchText.value != nonEmpty) {
        _hasSearchText.value = nonEmpty;
      }

      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 220), () {
        if (controller.searchQuery.value != text) {
          controller.searchQuery.value = text;
        }
      });
    });

    _searchSub = controller.searchQuery.listen((value) {
      if (value.isEmpty && _searchCtrl.text.isNotEmpty) {
        _searchCtrl.clear();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchSub?.cancel();
    _searchCtrl.dispose();
    _isFabVisible.dispose();
    _hasSearchText.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuestionListController>(tag: 'list')) {
        Get.delete<QuestionListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    controller.searchQuery.value = '';
  }

  void _setViewMode({required bool grid, required bool isMobile}) {
    _isGridMode.value = grid;
    if (grid) {
      if (isMobile) {
        controller.folderMobileCols.value = 2;
      } else {
        if (controller.folderDesktopCols.value <= 1) {
          controller.folderDesktopCols.value = 3;
        }
        if (controller.questionDesktopCols.value <= 1) {
          controller.questionDesktopCols.value = 2;
        }
      }
    } else {
      if (isMobile) {
        controller.folderMobileCols.value = 1;
      } else {
        controller.folderDesktopCols.value = 1;
        controller.questionDesktopCols.value = 1;
      }
    }
  }

  List<QuestionModel> get _filteredQuestions {
    final all = controller.displayItems;
    final filter = _selectedTypeFilter.value;
    if (filter == 'all') return all;
    return all.where((q) {
      if (filter == 'single') return q.questionType == QuestionType.mcqSingleAnswer;
      if (filter == 'multiple') return q.questionType == QuestionType.mcqMultipleAnswer;
      if (filter == 'subjective') return q.questionType == QuestionType.subjective;
      return true;
    }).toList();
  }

  void _openReceiveShareDialog() {
    QuestionShareDialog.showReceiveDialog(
      context,
      currentActiveGroup: controller.currentActiveGroup,
      onReceivedSuccess: controller.refreshData,
    );
  }

  // ===========================================================================
  // OPTIMISTIC LOCAL DELETE & MOVE WITH SERVER SYNC + AUTOMATIC ROLLBACK GUARD
  // ===========================================================================

  Future<void> _handleOptimisticDeleteQuestion(QuestionModel item) async {
    final String? id = item.id;
    if (id == null || id.isEmpty || _pendingActionIds.contains(id)) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('confirm_delete_question_title'),
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _textPrimary),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_question_message'),
          style: TextStyle(fontSize: 12, color: _textSecondary),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textSecondary),
            ),
          ),
          DynamicButton(
            backgroundColor: _dangerSoft,
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.pop(dialogCtx, true),
            builder: (_) => Text(
              AppHelper.translate('delete_label'),
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final int originalIndex = controller.displayItems.indexWhere((q) => q.id == id);
    if (originalIndex == -1) return;

    _pendingActionIds.add(id);
    final QuestionModel backupItem = controller.displayItems[originalIndex];
    final bool wasSelected = controller.selectedQuestions.contains(id);

    // 1. Instant local removal so UI feels 0ms responsive
    controller.displayItems.removeAt(originalIndex);
    controller.selectedQuestions.remove(id);

    // 2. Permanent deletion on Firestore in background with rollback guard
    try {
      await Get.find<FirestoreReferences>().questionRef.doc(id).delete();
      if (mounted) {
        AppSnackbar.success(context, AppHelper.translate('question_deleted_instant'));
      }
    } catch (e) {
      // Automatic rollback if server deletion fails
      final int safeIndex = originalIndex.clamp(0, controller.displayItems.length);
      controller.displayItems.insert(safeIndex, backupItem);
      if (wasSelected && !controller.selectedQuestions.contains(id)) {
        controller.selectedQuestions.add(id);
      }
      if (mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_delete_question")}: $e');
      }
    } finally {
      _pendingActionIds.remove(id);
    }
  }

  Future<void> _handleOptimisticBulkDelete() async {
    final List<String> selectedIds = List<String>.from(controller.selectedQuestions);
    if (selectedIds.isEmpty) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('confirm_bulk_delete_title', args: [selectedIds.length.toString()]),
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _textPrimary),
        ),
        content: Text(
          AppHelper.translate('confirm_bulk_delete_message'),
          style: TextStyle(fontSize: 12, color: _textSecondary),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textSecondary),
            ),
          ),
          DynamicButton(
            backgroundColor: _dangerSoft,
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.pop(dialogCtx, true),
            builder: (_) => Text(
              AppHelper.translate('delete_label'),
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final Set<String> idSet = selectedIds.toSet();
    final List<QuestionModel> backupDisplayItems = List<QuestionModel>.from(controller.displayItems);

    // 1. Instant local removal
    controller.displayItems.removeWhere((q) => q.id != null && idSet.contains(q.id));
    controller.selectedQuestions.clear();

    // 2. Permanent batch deletion on Firestore in background (chunked at 400 per batch)
    try {
      final firestoreRef = Get.find<FirestoreReferences>();
      const int chunkSize = 400;
      for (int i = 0; i < selectedIds.length; i += chunkSize) {
        final end = (i + chunkSize < selectedIds.length) ? i + chunkSize : selectedIds.length;
        final chunk = selectedIds.sublist(i, end);
        final batch = FirebaseFirestore.instance.batch();
        for (final qId in chunk) {
          batch.delete(firestoreRef.questionRef.doc(qId));
        }
        await batch.commit();
      }
      if (mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('questions_deleted_instant', args: [selectedIds.length.toString()]),
        );
      }
    } catch (e) {
      // Automatic rollback if server batch deletion fails
      controller.displayItems.assignAll(backupDisplayItems);
      controller.selectedQuestions.assignAll(selectedIds);
      if (mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_delete_question")}: $e');
      }
    }
  }

  Future<void> _handleOptimisticMoveQuestion(QuestionModel question, String? targetGroupId) async {
    final String? id = question.id;
    if (id == null || id.isEmpty || _pendingActionIds.contains(id)) return;

    final String? currentGroupId = controller.currentActiveGroup?.id;
    if (targetGroupId == currentGroupId) return;

    final int originalIndex = controller.displayItems.indexWhere((q) => q.id == id);
    QuestionModel? backupItem;
    if (originalIndex != -1) {
      backupItem = controller.displayItems[originalIndex];
      controller.displayItems.removeAt(originalIndex);
      controller.selectedQuestions.remove(id);
    }

    _pendingActionIds.add(id);
    try {
      await controller.moveQuestion(id, targetGroupId);
    } catch (e) {
      if (backupItem != null) {
        final int safeIndex = originalIndex.clamp(0, controller.displayItems.length);
        controller.displayItems.insert(safeIndex, backupItem);
      }
      if (mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_move_question")}: $e');
      }
    } finally {
      _pendingActionIds.remove(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    opacity: isVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Padding(
                      // Clearance so FAB is never covered by Mobile Bottom Navigation Bar
                      padding: EdgeInsets.only(bottom: isMobile ? 84.0 : 16.0),
                      child: FloatingActionButton.extended(
                        heroTag: 'question_bank_fab',
                        onPressed: () => _showMobileCreateBottomSheet(context),
                        backgroundColor: _primarySoft,
                        elevation: 3,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        icon: const Icon(Remix.add_line, color: Colors.white, size: 18),
                        label: Text(
                          AppHelper.translate('add_new').toTitleCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            )
          : null,
      body: SizedBox.expand(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
            boxShadow: !isDesktop
                ? [
                    BoxShadow(
                      color: theme.shadowColor.withOpacity(0.015),
                      blurRadius: 15,
                      offset: const Offset(0, -2),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.direction == ScrollDirection.reverse) {
                  if (_isFabVisible.value) _isFabVisible.value = false;
                } else if (notification.direction == ScrollDirection.forward) {
                  if (!_isFabVisible.value) _isFabVisible.value = true;
                }
                return false;
              },
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // --- SECTION 1: TOP HEADER & MINIMALIST DIRECTORY BAR ---
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 16 : 24,
                        16,
                        isMobile ? 16 : 24,
                        10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTopHeader(isMobile),
                          const SizedBox(height: 12),
                          _buildDirectoryOverviewBar(isMobile),
                        ],
                      ),
                    ),
                  ),

                  // --- SECTION 2: STICKY SEARCH, QUICK TYPE PILLS & VIEW TOGGLE ---
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _QuestionStickyHeaderDelegate(
                      height: 84.0,
                      child: Container(
                        color: _cardBg,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 34,
                                    child: TextField(
                                      controller: _searchCtrl,
                                      style: TextStyle(fontSize: 11.5, color: _textPrimary),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate('search_here').toSentenceCase(),
                                        hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                                        prefixIcon: Icon(Remix.search_line, size: 14, color: _textSecondary),
                                        suffixIcon: ValueListenableBuilder<bool>(
                                          valueListenable: _hasSearchText,
                                          builder: (context, hasText, _) {
                                            if (!hasText) return const SizedBox.shrink();
                                            return IconButton(
                                              padding: EdgeInsets.zero,
                                              icon: Icon(
                                                Remix.close_circle_fill,
                                                size: 14,
                                                color: _textSecondary,
                                              ),
                                              onPressed: _clearSearch,
                                            );
                                          },
                                        ),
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
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Obx(() {
                                  if (controller.displayItems.isEmpty) return const SizedBox.shrink();
                                  final bool allSelected = controller.selectedQuestions.length == controller.displayItems.length && controller.displayItems.isNotEmpty;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: InkWell(
                                      onTap: controller.toggleSelectAll,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        height: 34,
                                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 9 : 11),
                                        decoration: BoxDecoration(
                                          color: allSelected ? _primarySoft.withOpacity(0.10) : _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: allSelected ? _primarySoft.withOpacity(0.4) : _borderColor,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              allSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                              size: 14,
                                              color: allSelected ? _primarySoft : _textSecondary,
                                            ),
                                            if (!isMobile) ...[
                                              const SizedBox(width: 5),
                                              Text(
                                                AppHelper.translate('select_all'),
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: allSelected ? FontWeight.w600 : FontWeight.w400,
                                                  color: allSelected ? _primarySoft : _textSecondary,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                // View Layout Toggle Pill (Grid vs List)
                                Obx(() {
                                  final bool isGrid = _isGridMode.value;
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
                                        _buildSmartViewPill(
                                          icon: Remix.grid_fill,
                                          label: AppHelper.translate('grid_view_short'),
                                          active: isGrid,
                                          isMobile: isMobile,
                                          onTap: () => _setViewMode(grid: true, isMobile: isMobile),
                                        ),
                                        _buildSmartViewPill(
                                          icon: Remix.list_check_2,
                                          label: AppHelper.translate('list_view_short'),
                                          active: !isGrid,
                                          isMobile: isMobile,
                                          onTap: () => _setViewMode(grid: false, isMobile: isMobile),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Baris 2: Quick Filter Tipe Soal
                            Obx(() {
                              final allItems = controller.displayItems;
                              int singleCount = 0;
                              int multiCount = 0;
                              int subjCount = 0;
                              for (final q in allItems) {
                                if (q.questionType == QuestionType.mcqSingleAnswer) {
                                  singleCount++;
                                } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
                                  multiCount++;
                                } else if (q.questionType == QuestionType.subjective) {
                                  subjCount++;
                                }
                              }
                              final activeFilter = _selectedTypeFilter.value;

                              return SizedBox(
                                height: 26,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  children: [
                                    _buildTypeFilterPill(
                                      label: AppHelper.translate('all'),
                                      count: allItems.length,
                                      active: activeFilter == 'all',
                                      color: _primarySoft,
                                      onTap: () => _selectedTypeFilter.value = 'all',
                                    ),
                                    const SizedBox(width: 6),
                                    _buildTypeFilterPill(
                                      label: AppHelper.translate('mcq_single_short'),
                                      count: singleCount,
                                      active: activeFilter == 'single',
                                      color: _infoSoft,
                                      onTap: () => _selectedTypeFilter.value = activeFilter == 'single' ? 'all' : 'single',
                                    ),
                                    const SizedBox(width: 6),
                                    _buildTypeFilterPill(
                                      label: AppHelper.translate('mcq_multiple_short'),
                                      count: multiCount,
                                      active: activeFilter == 'multiple',
                                      color: _orangeSoft,
                                      onTap: () => _selectedTypeFilter.value = activeFilter == 'multiple' ? 'all' : 'multiple',
                                    ),
                                    const SizedBox(width: 6),
                                    _buildTypeFilterPill(
                                      label: AppHelper.translate('subjective_short'),
                                      count: subjCount,
                                      active: activeFilter == 'subjective',
                                      color: _successSoft,
                                      onTap: () => _selectedTypeFilter.value = activeFilter == 'subjective' ? 'all' : 'subjective',
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // --- SECTION 3A: LOADING / EMPTY STATE SLIVER ---
                  Obx(() {
                    if (controller.isLoading.value && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(48.0),
                            child: LoadingAnimationWidget(),
                          ),
                        ),
                      );
                    }

                    if (controller.currentGroups.isEmpty && controller.displayItems.isEmpty && controller.searchQuery.value.isEmpty) {
                      return SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 12),
                        sliver: SliverToBoxAdapter(
                          child: _buildEmptyState(),
                        ),
                      );
                    }

                    return const SliverToBoxAdapter(child: SizedBox.shrink());
                  }),

                  // --- SECTION 3B: FOLDERS HEADER SLIVER ---
                  Obx(() {
                    if (controller.currentGroups.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }
                    return SliverPadding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 12, isMobile ? 16 : 24, 10),
                      sliver: SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          title: AppHelper.translate('folders'),
                          count: controller.currentGroups.length,
                          icon: Remix.folder_2_line,
                          color: _warningSoft,
                          isMobile: isMobile,
                          isFolder: true,
                        ),
                      ),
                    );
                  }),

                  // --- SECTION 3C: LAZY FOLDERS SLIVER GRID / LIST ---
                  Obx(() {
                    final groups = controller.currentGroups;
                    if (groups.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }

                    final bool gridActive = _isGridMode.value;
                    final int rawCols = isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value;
                    final int cols = gridActive ? (rawCols > 1 ? rawCols : (isMobile ? 2 : 3)) : 1;
                    final bool isGridCard = cols > 1;

                    return SliverPadding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 0, isMobile ? 16 : 24, 20),
                      sliver: SliverMasonryGrid.count(
                        crossAxisCount: cols,
                        crossAxisSpacing: isMobile ? 10 : 12,
                        mainAxisSpacing: isMobile ? 10 : 12,
                        childCount: groups.length,
                        itemBuilder: (ctx, index) {
                          final group = groups[index];
                          return RepaintBoundary(
                            child: _FolderCardWidget(
                              key: ValueKey(group.id),
                              group: group,
                              isGridMode: isGridCard,
                              isDark: _isDark,
                              cardBg: _cardBg,
                              scaffoldBg: _scaffoldBg,
                              borderColor: _borderColor,
                              textPrimary: _textPrimary,
                              textSecondary: _textSecondary,
                              primaryColor: _primarySoft,
                              onTap: () => controller.enterGroup(group),
                              onAddQuestion: () async {
                                final result = await AppRoutes.pushGlobalScreen(
                                  child: QuestionFormScreen(initialGroup: group),
                                );
                                if (result != null) await controller.refreshData();
                              },
                              onEdit: () => _showAddFolderDialog(context, existingGroup: group),
                              onMove: () => _showMoveGroupDialog(context, group),
                              onShare: () => QuestionShareDialog.showShareFolderDialog(context, folder: group),
                              onDelete: () => controller.confirmDeleteGroup(group),
                            ),
                          );
                        },
                      ),
                    );
                  }),

                  // --- SECTION 3D: QUESTIONS HEADER SLIVER ---
                  Obx(() {
                    final filtered = _filteredQuestions;
                    if (filtered.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }
                    return SliverPadding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 4, isMobile ? 16 : 24, 10),
                      sliver: SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          title: AppHelper.translate('questions'),
                          count: filtered.length,
                          icon: Remix.file_list_3_line,
                          color: _primarySoft,
                          isMobile: isMobile,
                          isFolder: false,
                        ),
                      ),
                    );
                  }),

                  // --- SECTION 3E: LAZY QUESTIONS SLIVER GRID / LIST ---
                  Obx(() {
                    final items = _filteredQuestions;
                    if (items.isEmpty) {
                      if ((controller.searchQuery.value.isNotEmpty || _selectedTypeFilter.value != 'all') && controller.currentGroups.isEmpty && !controller.isLoading.value) {
                        return SliverToBoxAdapter(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 44.0),
                              child: Column(
                                children: [
                                  Icon(Remix.search_eye_line, size: 34, color: _textSecondary.withOpacity(0.45)),
                                  const SizedBox(height: 10),
                                  Text(
                                    AppHelper.translate("no_matches_found"),
                                    style: TextStyle(
                                      color: _textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }

                    final bool gridActive = _isGridMode.value;
                    final int desktopCols = gridActive ? (controller.questionDesktopCols.value > 1 ? controller.questionDesktopCols.value : 2) : 1;
                    final int cols = isMobile ? 1 : desktopCols;
                    final bool compactList = !gridActive;

                    return SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                      sliver: SliverMasonryGrid.count(
                        crossAxisCount: cols,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 12,
                        childCount: items.length,
                        itemBuilder: (ctx, index) {
                          final item = items[index];
                          return RepaintBoundary(
                            child: _QuestionCardWidget(
                              key: ValueKey(item.id ?? index),
                              question: item,
                              index: index,
                              isCompactList: compactList,
                              selectedQuestionsRx: controller.selectedQuestions,
                              cardBg: _cardBg,
                              scaffoldBg: _scaffoldBg,
                              borderColor: _borderColor,
                              textPrimary: _textPrimary,
                              textSecondary: _textSecondary,
                              primaryColor: _primarySoft,
                              successColor: _successSoft,
                              warningColor: _warningSoft,
                              orangeColor: _orangeSoft,
                              onToggleSelect: () => controller.toggleSelection(item.id),
                              onEdit: () => controller.edit(item),
                              onMove: () => _showMoveQuestionDialog(context, item),
                              onDelete: () => _handleOptimisticDeleteQuestion(item),
                              onTap: () => _showQuestionDetailSheet(context, item, index),
                            ),
                          );
                        },
                      ),
                    );
                  }),

                  // --- SECTION 4: FOOTER STATUS & LOAD MORE ---
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 16 : 24,
                      16,
                      isMobile ? 16 : 24,
                      isMobile ? 120 : 36,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _buildInlineFooterStatus(),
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

  // ===========================================================================
  // TOP HEADER
  // ===========================================================================
  Widget _buildTopHeader(bool isMobile) {
    final bool isAdmin = controller.user?.role == 'admin';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('question_bank').toTitleCase(),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Obx(() {
                final activeFolder = controller.breadcrumbs.isNotEmpty ? (controller.breadcrumbs.last.title ?? AppHelper.translate('folders')) : AppHelper.translate('main_directory');
                return Text(
                  AppHelper.translate(
                    'folder_and_question_summary',
                    args: [
                      activeFolder,
                      controller.currentGroups.length.toString(),
                      controller.displayItems.length.toString(),
                    ],
                  ),
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
              }),
            ],
          ),
        ),

        // Optimistic Bulk Delete Button
        Obx(() {
          if (controller.selectedQuestions.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: _handleOptimisticBulkDelete,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 33,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                decoration: BoxDecoration(
                  color: _dangerSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.delete_bin_4_line, size: 13.5, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      isMobile
                          ? '${controller.selectedQuestions.length}'
                          : AppHelper.translate(
                              'delete_selected_count',
                              args: [controller.selectedQuestions.length.toString()],
                            ),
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
          );
        }),

        // Teacher Filter (Admin)
        if (isAdmin) ...[
          Obx(() {
            final selectedName = controller.selectedTeacher.value?.name;
            final isActive = selectedName != null;
            return InkWell(
              onTap: () => TeacherSelectBottomSheet.show(
                context,
                selectedTeacher: controller.selectedTeacher.value,
                onTeacherSelected: (teacher) {
                  controller.selectedTeacher.value = teacher;
                  controller.refreshData();
                },
              ),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 33,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: isActive ? _primarySoft.withOpacity(0.08) : _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isActive ? _primarySoft.withOpacity(0.35) : _borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Remix.user_3_line,
                      size: 13.5,
                      color: isActive ? _primarySoft : _textSecondary,
                    ),
                    if (!isMobile || isActive) ...[
                      const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: isMobile ? 80 : 125),
                        child: Text(
                          selectedName ?? AppHelper.translate('teacher'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                            color: isActive ? _primarySoft : _textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    if (isActive) ...[
                      const SizedBox(width: 5),
                      InkWell(
                        onTap: () {
                          controller.selectedTeacher.value = null;
                          controller.refreshData();
                        },
                        child: const Icon(Remix.close_circle_fill, size: 13, color: _primarySoft),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(width: 6),
        ],

        if (!isMobile) ...[
          _buildHeaderActionButton(
            icon: Remix.download_2_line,
            label: 'Terima Folder',
            color: _successSoft,
            filled: false,
            onTap: _openReceiveShareDialog,
          ),
          const SizedBox(width: 6),
          _buildHeaderActionButton(
            icon: Remix.folder_add_line,
            label: AppHelper.translate("new_folder"),
            color: _warningSoft,
            filled: false,
            onTap: () => _showAddFolderDialog(context),
          ),
          const SizedBox(width: 6),
          _buildHeaderActionButton(
            icon: Remix.file_excel_2_line,
            label: AppHelper.translate('import_excel'),
            color: _successSoft,
            filled: false,
            onTap: () async {
              final result = await AppRoutes.pushGlobalScreen(
                child: QuestionImportScreen(initialGroup: controller.currentActiveGroup),
              );
              if (result != null) await controller.refreshData();
            },
          ),
          const SizedBox(width: 6),
          _buildHeaderActionButton(
            icon: Remix.sparkling_2_line,
            label: AppHelper.translate('create_with_ai'),
            color: _infoSoft,
            filled: false,
            onTap: () async {
              final result = await AppRoutes.pushGlobalScreen(
                child: AiQuestionCreationScreen(initialGroup: controller.currentActiveGroup),
              );
              if (result != null) await controller.refreshData();
            },
          ),
          const SizedBox(width: 6),
          _buildHeaderActionButton(
            icon: Remix.add_line,
            label: AppHelper.translate('add_new').toTitleCase(),
            color: _primarySoft,
            filled: true,
            onTap: () async {
              final result = await AppRoutes.pushGlobalScreen(
                child: QuestionFormScreen(initialGroup: controller.currentActiveGroup),
              );
              if (result != null) await controller.refreshData();
            },
          ),
        ] else ...[
          InkWell(
            onTap: _openReceiveShareDialog,
            borderRadius: BorderRadius.circular(9),
            child: Container(
              height: 33,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _borderColor),
              ),
              child: const Icon(Remix.download_2_line, size: 14.5, color: _successSoft),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => _showAddFolderDialog(context),
            borderRadius: BorderRadius.circular(9),
            child: Container(
              height: 33,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _borderColor),
              ),
              child: const Icon(Remix.folder_add_line, size: 14.5, color: _warningSoft),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeaderActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: filled ? color : _scaffoldBg,
          borderRadius: BorderRadius.circular(9),
          border: filled ? null : Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: filled ? Colors.white : color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: filled ? Colors.white : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DIRECTORY BREADCRUMB & QUICK SHORTCUT BAR
  // ===========================================================================
  Widget _buildDirectoryOverviewBar(bool isMobile) {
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
                if (controller.breadcrumbs.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => controller.goToBreadcrumb(controller.breadcrumbs.length - 2),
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
              Expanded(child: _buildBreadcrumbs(isMobile)),
              Obx(() {
                final activeGroup = controller.currentActiveGroup;
                if (activeGroup == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Tooltip(
                    message: 'Bagikan Folder Ini (Live)',
                    child: InkWell(
                      onTap: () => QuestionShareDialog.showShareFolderDialog(context, folder: activeGroup),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: _infoSoft.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: _infoSoft.withOpacity(0.30)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.share_forward_line, size: 11.5, color: _infoSoft),
                            if (!isMobile) ...[
                              const SizedBox(width: 4),
                              const Text(
                                'Bagikan',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: _infoSoft,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(width: 8),
              Obx(() {
                final totalMarks = controller.displayItems.fold<double>(
                  0,
                  (sum, item) => sum + (item.mark ?? 1.0),
                );
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.medal_line, size: 11.5, color: _warningSoft),
                      const SizedBox(width: 4),
                      Text(
                        '${totalMarks.toStringAsFixed(totalMarks.truncateToDouble() == totalMarks ? 0 : 1)} ${AppHelper.translate("pts_short")}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
          if (isMobile) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildMobileQuickShortcut(
                    icon: Remix.quill_pen_line,
                    label: AppHelper.translate('add_new').toTitleCase(),
                    color: _primarySoft,
                    onTap: () async {
                      final result = await AppRoutes.pushGlobalScreen(
                        child: QuestionFormScreen(initialGroup: controller.currentActiveGroup),
                      );
                      if (result != null) await controller.refreshData();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildMobileQuickShortcut(
                    icon: Remix.file_excel_2_line,
                    label: AppHelper.translate('import'),
                    color: _successSoft,
                    onTap: () async {
                      final result = await AppRoutes.pushGlobalScreen(
                        child: QuestionImportScreen(initialGroup: controller.currentActiveGroup),
                      );
                      if (result != null) await controller.refreshData();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildMobileQuickShortcut(
                    icon: Remix.sparkling_2_line,
                    label: AppHelper.translate('smart_create_short'),
                    color: _infoSoft,
                    onTap: () async {
                      final result = await AppRoutes.pushGlobalScreen(
                        child: AiQuestionCreationScreen(initialGroup: controller.currentActiveGroup),
                      );
                      if (result != null) await controller.refreshData();
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileQuickShortcut({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: _textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreadcrumbs(bool isMobile) {
    return Obx(() {
      final List<Widget> trails = [];
      final bool isRoot = controller.breadcrumbs.isEmpty;

      trails.add(
        InkWell(
          onTap: () => controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(7),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
            decoration: BoxDecoration(
              color: isRoot ? _primarySoft.withOpacity(0.10) : _cardBg,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: isRoot ? _primarySoft.withOpacity(0.3) : _borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.home_4_line,
                  size: 11.5,
                  color: isRoot ? _primarySoft : _textSecondary,
                ),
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

      for (int i = 0; i < controller.breadcrumbs.length; i++) {
        final bool isLast = i == controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.5),
            child: Icon(Remix.arrow_right_s_line, size: 12.5, color: _textSecondary),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(7),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
              decoration: BoxDecoration(
                color: isLast ? _primarySoft.withOpacity(0.10) : _cardBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: isLast ? _primarySoft.withOpacity(0.3) : _borderColor,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Remix.folder_2_fill,
                    size: 11.5,
                    color: isLast ? _primarySoft : _warningSoft,
                  ),
                  const SizedBox(width: 4.5),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isMobile ? 115 : 175),
                    child: Text(
                      controller.breadcrumbs[i].title ?? AppHelper.translate('untitled'),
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

  Widget _buildSmartViewPill({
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
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? Colors.white : _textSecondary),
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
        ),
      ),
    );
  }

  Widget _buildTypeFilterPill({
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
          border: Border.all(
            color: active ? color.withOpacity(0.4) : _borderColor,
          ),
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
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: active ? color : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION HEADERS, EMPTY STATE & FOOTER
  // ===========================================================================
  Widget _buildSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required bool isMobile,
    required bool isFolder,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4.5),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 13, color: color),
            ),
            const SizedBox(width: 7),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                color: _textPrimary,
              ),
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
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
            ),
          ],
        ),
        Obx(() {
          final bool isGrid = _isGridMode.value;
          int cols = 1;
          if (isFolder) {
            cols = isGrid ? (isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value) : 1;
          } else {
            cols = isGrid ? (isMobile ? 1 : controller.questionDesktopCols.value) : 1;
          }
          if (!isFolder && isMobile) return const SizedBox.shrink();

          return InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () {
              if (isFolder) {
                controller.toggleFolderColumns(isMobile);
                final updatedCols = isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value;
                _isGridMode.value = updatedCols > 1;
              } else {
                controller.toggleQuestionColumns(isMobile);
                _isGridMode.value = controller.questionDesktopCols.value > 1;
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    cols > 1 ? Remix.grid_fill : Remix.list_check_2,
                    size: 12,
                    color: _textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    cols > 1 ? '${cols}x' : AppHelper.translate('list_view_short'),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSecondary),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 18),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      width: double.infinity,
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(Remix.folder_open_line, size: 32, color: _primarySoft),
          ),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("empty_folder"),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate("no_questions_subfolders"),
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _buildHeaderActionButton(
                icon: Remix.folder_add_line,
                label: AppHelper.translate("new_folder"),
                color: _warningSoft,
                filled: false,
                onTap: () => _showAddFolderDialog(context),
              ),
              _buildHeaderActionButton(
                icon: Remix.add_line,
                label: AppHelper.translate('add_new').toTitleCase(),
                color: _primarySoft,
                filled: true,
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(
                    child: QuestionFormScreen(initialGroup: controller.currentActiveGroup),
                  );
                  if (result != null) await controller.refreshData();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInlineFooterStatus() {
    return Obx(() {
      final isLoading = controller.isLoading.value;
      final hasMore = controller.hasMorePages.value;
      final count = _filteredQuestions.length;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                AppHelper.translate(
                  'showing_questions_in_view',
                  args: [count.toString()],
                ),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: _textSecondary),
              ),
            ),
            if (hasMore)
              SizedBox(
                height: 28,
                child: DynamicButton(
                  onTap: isLoading ? () {} : () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
                  backgroundColor: _primarySoft,
                  hoverColor: _primarySoft,
                  borderRadius: BorderRadius.circular(7),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading) const SizedBox(width: 12, height: 12, child: LoadingAnimationWidget()) else const Icon(Remix.download_cloud_2_line, color: Colors.white, size: 12.5),
                      const SizedBox(width: 5),
                      Text(
                        isLoading ? AppHelper.translate('loading') : AppHelper.translate('load_more'),
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: Colors.white),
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

  // ===========================================================================
  // DIALOGS & BOTTOM SHEETS
  // ===========================================================================
  void _showMobileCreateBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate("create_or_import_question"),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      color: _textPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(ctx),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Icon(Remix.close_line, size: 15, color: _textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate("choose_question_action_subtitle"),
                style: TextStyle(fontSize: 11, color: _textSecondary),
              ),
              const SizedBox(height: 14),
              _buildActionOptionTile(
                icon: Remix.folder_add_line,
                color: _warningSoft,
                title: AppHelper.translate("new_folder"),
                subtitle: AppHelper.translate("new_folder_desc"),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddFolderDialog(context);
                },
              ),
              const SizedBox(height: 8),
              _buildActionOptionTile(
                icon: Remix.quill_pen_line,
                color: _primarySoft,
                title: AppHelper.translate('add_new').toTitleCase(),
                subtitle: AppHelper.translate("manual_question_desc"),
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await AppRoutes.pushGlobalScreen(
                    child: QuestionFormScreen(initialGroup: controller.currentActiveGroup),
                  );
                  if (result != null) await controller.refreshData();
                },
              ),
              const SizedBox(height: 8),
              _buildActionOptionTile(
                icon: Remix.file_excel_2_line,
                color: _successSoft,
                title: AppHelper.translate('import_excel'),
                subtitle: AppHelper.translate("import_question_desc"),
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await AppRoutes.pushGlobalScreen(
                    child: QuestionImportScreen(initialGroup: controller.currentActiveGroup),
                  );
                  if (result != null) await controller.refreshData();
                },
              ),
              const SizedBox(height: 8),
              _buildActionOptionTile(
                icon: Remix.sparkling_2_line,
                color: _infoSoft,
                title: AppHelper.translate('create_with_ai'),
                subtitle: AppHelper.translate("smart_create_desc"),
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await AppRoutes.pushGlobalScreen(
                    child: AiQuestionCreationScreen(initialGroup: controller.currentActiveGroup),
                  );
                  if (result != null) await controller.refreshData();
                },
              ),
              const SizedBox(height: 8),
              _buildActionOptionTile(
                icon: Remix.download_2_line,
                color: _successSoft,
                title: 'Terima Folder Soal (Kode 6-Digit)',
                subtitle: 'Masukkan kode sesi live dari guru pengirim',
                onTap: () {
                  Navigator.pop(ctx);
                  _openReceiveShareDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionOptionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8.5),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10.5, color: _textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 16, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  void _showQuestionDetailSheet(BuildContext context, QuestionModel item, int index) {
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
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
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
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          QuestionModel.questionTypeText(item.questionType) ?? AppHelper.translate('question_detail'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                          ),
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
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: _warningSoft,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Icon(Remix.close_line, size: 15, color: _textSecondary),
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
                        const SizedBox(height: 16),

                        if (item.questionType == QuestionType.mcqSingleAnswer || item.questionType == QuestionType.mcqMultipleAnswer) ...[
                          Text(
                            AppHelper.translate("options"),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                              color: _textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...((item.mcqOptions ?? []).asMap().entries.map((entry) {
                            final int optIdx = entry.key;
                            final opt = entry.value;
                            final isCorrect = item.mcqAnswers?.contains(opt.id) ?? false;
                            final String optionLetter = String.fromCharCode(65 + (optIdx % 26));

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
                                      border: Border.all(
                                        color: isCorrect ? _successSoft : _borderColor,
                                      ),
                                    ),
                                    child: Text(
                                      optionLetter,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: isCorrect ? Colors.white : _textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _FastListMarkdownMathText(
                                      data: opt.text ?? '',
                                      textStyle: TextStyle(
                                        fontSize: 12.5,
                                        color: _textPrimary,
                                        fontWeight: isCorrect ? FontWeight.w500 : FontWeight.w400,
                                      ),
                                      borderColor: _borderColor,
                                      cardBg: _cardBg,
                                    ),
                                  ),
                                  if (isCorrect) const Icon(Remix.checkbox_circle_fill, color: _successSoft, size: 16),
                                ],
                              ),
                            );
                          })),
                        ],

                        if (item.explanation != null && item.explanation!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            AppHelper.translate("explanation_label"),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                              color: _textSecondary,
                            ),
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
                            child: _FastListMarkdownMathText(
                              data: item.explanation!,
                              textStyle: TextStyle(fontSize: 12, height: 1.45, color: _textPrimary),
                              borderColor: _borderColor,
                              cardBg: _cardBg,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showMoveQuestionDialog(context, item);
                              },
                              icon: const Icon(Remix.folder_transfer_line, size: 14),
                              label: Text(
                                AppHelper.translate("move_to_folder"),
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                controller.edit(item);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primarySoft,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Remix.edit_box_line, size: 14),
                              label: Text(
                                AppHelper.translate("edit"),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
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

  Future<void> _showAddFolderDialog(BuildContext context, {QuestionGroupModel? existingGroup}) async {
    final TextEditingController nameCtrl = TextEditingController(text: existingGroup?.title);
    final bool isEdit = existingGroup != null;
    final bool isAdmin = user?.role == 'admin';

    UserModel? initialTeacher;
    if (isAdmin) {
      if (isEdit && existingGroup.authorId != null && existingGroup.authorId!.isNotEmpty) {
        initialTeacher = controller.teachers.firstWhereOrNull((t) => t.id == existingGroup.authorId);
        if (initialTeacher == null) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => const Center(child: LoadingAnimationWidget()),
          );
          initialTeacher = await UserService.getUserById(existingGroup.authorId!);
          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }
        }
      } else {
        initialTeacher = controller.selectedTeacher.value;
      }
    }

    if (!context.mounted) {
      nameCtrl.dispose();
      return;
    }

    final ValueNotifier<UserModel?> selectedTeacherNotifier = ValueNotifier<UserModel?>(initialTeacher);

    await showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isEdit ? AppHelper.translate("rename_folder") : AppHelper.translate("new_folder"),
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: _textPrimary),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isAdmin) ...[
                  ValueListenableBuilder<UserModel?>(
                    valueListenable: selectedTeacherNotifier,
                    builder: (context, selectedTeacher, _) {
                      return DropdownSearchFieldWidget<UserModel?>(
                        labelText: AppHelper.translate('teacher_optional_label'),
                        hintText: AppHelper.translate('leave_empty_assign_admin'),
                        selectedValue: selectedTeacher,
                        asyncItems: (filter) async {
                          List<UserModel?> data = [];
                          data.addAll(await UserService.getUserByType('teacher'));
                          data.sort((a, b) => (a?.name ?? '').compareTo((b?.name ?? '')));
                          return data;
                        },
                        itemAsString: (UserModel? item) => item?.name ?? '',
                        onChanged: (item) => selectedTeacherNotifier.value = item,
                        compareFn: (i, s) => i?.id == s?.id,
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                TextField(
                  controller: nameCtrl,
                  autofocus: !isAdmin,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate("folder_name"),
                  ),
                ),
              ],
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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

              if (isEdit) {
                controller.updateGroup(existingGroup.id, title, teacher: selectedTeacherNotifier.value);
              } else {
                controller.createGroup(title, teacher: selectedTeacherNotifier.value);
              }
              Navigator.pop(dialogCtx);
            },
            builder: (_) => Text(
              isEdit ? AppHelper.translate("update") : AppHelper.translate("create_label"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    selectedTeacherNotifier.dispose();
  }

  Future<void> _showMoveGroupDialog(BuildContext context, QuestionGroupModel group) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents(group.id);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    _buildFolderSelectorDialog(
      context: context,
      title: AppHelper.translate("move_folder"),
      potentialParents: potentialParents,
      onSelected: (targetId) => controller.moveGroup(group.id, targetId),
    );
  }

  Future<void> _showMoveQuestionDialog(BuildContext context, QuestionModel question) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => const Center(child: LoadingAnimationWidget()),
    );

    final potentialParents = await controller.getAllPotentialParents(null);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    _buildFolderSelectorDialog(
      context: context,
      title: AppHelper.translate("move_to_folder"),
      potentialParents: potentialParents,
      onSelected: (targetId) => _handleOptimisticMoveQuestion(question, targetId),
    );
  }

  void _buildFolderSelectorDialog({
    required BuildContext context,
    required String title,
    required List<dynamic> potentialParents,
    required Function(String?) onSelected,
  }) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: _textPrimary),
        ),
        contentPadding: const EdgeInsets.only(top: 12, bottom: 8),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 420),
          child: SizedBox(
            width: double.maxFinite,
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
                          onSelected(null);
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
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate("move_to_main_directory"),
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
                      AppHelper.translate("no_other_folders"),
                      style: TextStyle(color: _textSecondary, fontSize: 11.5),
                    ),
                  );
                }

                final node = potentialParents[idx - 1];
                return InkWell(
                  onTap: () {
                    onSelected(node.group.id);
                    Navigator.pop(dialogCtx);
                  },
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 20.0 + (node.depth * 18.0),
                      right: 20,
                      top: 10,
                      bottom: 10,
                    ),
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
        actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("cancel"),
              style: TextStyle(color: _textSecondary, fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// STICKY HEADER DELEGATE
// =========================================================================
class _QuestionStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  _QuestionStickyHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _QuestionStickyHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

// =========================================================================
// PURE STATELESS CARDS (Zero State Allocation Overhead & RepaintBoundary)
// =========================================================================

class _FolderPalette {
  final Color bg;
  final Color border;
  final Color icon;
  const _FolderPalette({required this.bg, required this.border, required this.icon});
}

const List<_FolderPalette> _folderPalettes = [
  _FolderPalette(bg: Color(0xFFFFFBEB), border: Color(0xFFFDE68A), icon: Color(0xFFD97706)), // Amber
  _FolderPalette(bg: Color(0xFFEEF2FF), border: Color(0xFFC7D2FE), icon: Color(0xFF4F46E5)), // Indigo
  _FolderPalette(bg: Color(0xFFECFDF5), border: Color(0xFFA7F3D0), icon: Color(0xFF059669)), // Emerald
  _FolderPalette(bg: Color(0xFFF0F9FF), border: Color(0xFFBAE6FD), icon: Color(0xFF0284C7)), // Sky
  _FolderPalette(bg: Color(0xFFFAF5FF), border: Color(0xFFE9D5FF), icon: Color(0xFF9333EA)), // Purple
  _FolderPalette(bg: Color(0xFFFFF1F2), border: Color(0xFFFECDD3), icon: Color(0xFFE11D48)), // Rose
];

class _FolderCardWidget extends StatelessWidget {
  final QuestionGroupModel group;
  final bool isGridMode;
  final bool isDark;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color primaryColor;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback? onAddQuestion;
  final VoidCallback? onShare;

  const _FolderCardWidget({
    super.key,
    required this.group,
    required this.isGridMode,
    required this.isDark,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.primaryColor,
    required this.onTap,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
    this.onAddQuestion,
    this.onShare,
  });

  _FolderPalette get _palette {
    final key = group.title ?? group.id;
    return _folderPalettes[key.hashCode.abs() % _folderPalettes.length];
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
        child: isGridMode ? _buildGridLayout(palette) : _buildListLayout(palette),
      ),
    );
  }

  Widget _buildGridLayout(_FolderPalette palette) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                child: Icon(Remix.folder_2_fill, color: palette.icon, size: 17.5),
              ),
              const SizedBox(height: 9),
              Text(
                group.title ?? AppHelper.translate('untitled'),
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: textPrimary,
                  fontSize: 12,
                ),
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
                      style: TextStyle(
                        fontSize: 10,
                        color: textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: _buildOptionsMenu(),
        ),
      ],
    );
  }

  Widget _buildListLayout(_FolderPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
      child: Row(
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
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: textPrimary,
                    fontSize: 12,
                  ),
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
                        style: TextStyle(
                          fontSize: 10,
                          color: textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _buildOptionsMenu(),
        ],
      ),
    );
  }

  Widget _buildOptionsMenu() {
    return PopupMenuButton<String>(
      icon: Icon(Remix.more_2_fill, color: textSecondary, size: 15.5),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      color: cardBg,
      elevation: 3,
      tooltip: AppHelper.translate("options"),
      onSelected: (value) {
        if (value == 'add_question') onAddQuestion?.call();
        if (value == 'share') onShare?.call();
        if (value == 'edit') onEdit();
        if (value == 'move') onMove();
        if (value == 'delete') onDelete();
      },
      itemBuilder: (context) => [
        if (onAddQuestion != null)
          PopupMenuItem(
            value: 'add_question',
            child: Row(
              children: [
                Icon(Remix.add_circle_line, size: 14.5, color: primaryColor),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate("add_question"),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textPrimary),
                ),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Remix.edit_box_line, size: 14.5, color: primaryColor),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("rename_label"),
                style: TextStyle(fontSize: 11.5, color: textPrimary),
              ),
            ],
          ),
        ),
        if (onShare != null)
          PopupMenuItem(
            value: 'share',
            child: Row(
              children: [
                const Icon(Remix.share_forward_line, size: 14.5, color: Color(0xFF3B82F6)),
                const SizedBox(width: 8),
                Text(
                  'Bagikan Folder (Live)',
                  style: TextStyle(fontSize: 11.5, color: textPrimary),
                ),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'move',
          child: Row(
            children: [
              Icon(Remix.folder_transfer_line, size: 14.5, color: textPrimary),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("move_folder"),
                style: TextStyle(fontSize: 11.5, color: textPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Remix.delete_bin_4_line, size: 14.5, color: Color(0xFFF43F5E)),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("delete_label"),
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFF43F5E)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuestionCardWidget extends StatelessWidget {
  final QuestionModel question;
  final int index;
  final bool isCompactList;
  final RxSet<String> selectedQuestionsRx;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color primaryColor;
  final Color successColor;
  final Color warningColor;
  final Color orangeColor;
  final VoidCallback onToggleSelect;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const _QuestionCardWidget({
    super.key,
    required this.question,
    required this.index,
    required this.isCompactList,
    required this.selectedQuestionsRx,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.primaryColor,
    required this.successColor,
    required this.warningColor,
    required this.orangeColor,
    required this.onToggleSelect,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
    required this.onTap,
  });

  Color get _typeAccentColor {
    switch (question.questionType) {
      case QuestionType.mcqMultipleAnswer:
        return orangeColor;
      case QuestionType.subjective:
        return successColor;
      default:
        return primaryColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color typeColor = _typeAccentColor;
    final int optionCount = question.mcqOptions?.length ?? 0;
    final bool hasExplanation = question.explanation != null && question.explanation!.trim().isNotEmpty;

    // Pre-build static question content outside selection Obx so checkbox clicks never re-parse LaTeX/Quill!
    final Widget staticContentBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 9),
        RepaintBoundary(
          child: ViewQuestionContent(question: question),
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: borderColor),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildDotBadge(
              icon: Remix.medal_line,
              label: '${question.mark ?? 1} ${AppHelper.translate("pts_short")}',
              color: warningColor,
            ),
            const SizedBox(width: 6),
            if (question.timer != null)
              _buildDotBadge(
                icon: Remix.time_line,
                label: AppHelper.translate('seconds_short', args: [question.timer.toString()]),
                color: primaryColor,
              ),
            if (optionCount > 0) ...[
              const SizedBox(width: 6),
              _buildDotBadge(
                icon: Remix.list_check,
                label: AppHelper.translate('options_count_badge', args: [optionCount.toString()]),
                color: successColor,
              ),
            ],
            if (hasExplanation) ...[
              const SizedBox(width: 6),
              _buildDotBadge(
                icon: Remix.lightbulb_line,
                label: AppHelper.translate('explanation'),
                color: typeColor,
              ),
            ],
            const Spacer(),
            Icon(Remix.arrow_right_s_line, size: 14, color: textSecondary),
          ],
        ),
      ],
    );

    return Obx(() {
      final bool isSelected = selectedQuestionsRx.contains(question.id);

      return Material(
        color: isSelected ? primaryColor.withOpacity(0.04) : scaffoldBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: isSelected ? primaryColor.withOpacity(0.5) : borderColor,
            width: 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: primaryColor.withOpacity(0.03),
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 13,
              vertical: isCompactList ? 10 : 12.5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: Checkbox(
                        value: isSelected,
                        onChanged: (_) => onToggleSelect(),
                        activeColor: primaryColor,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        side: BorderSide(color: textSecondary.withOpacity(0.4)),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '#${index + 1}',
                        style: TextStyle(
                          fontSize: 10,
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: typeColor.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: typeColor.withOpacity(0.22)),
                      ),
                      child: Text(
                        QuestionModel.questionTypeText(question.questionType) ?? '',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: typeColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      icon: Icon(Remix.more_2_fill, color: textSecondary, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      color: cardBg,
                      elevation: 3,
                      tooltip: AppHelper.translate("options"),
                      onSelected: (value) {
                        if (value == 'edit') onEdit();
                        if (value == 'move') onMove();
                        if (value == 'delete') onDelete();
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Remix.edit_box_line, size: 14.5, color: primaryColor),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("edit"),
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'move',
                          child: Row(
                            children: [
                              Icon(Remix.folder_transfer_line, size: 14.5, color: textPrimary),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("move_to_folder"),
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textPrimary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              const Icon(Remix.delete_bin_4_line, size: 14.5, color: Color(0xFFF43F5E)),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("delete_label"),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFF43F5E),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                staticContentBody,
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildDotBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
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
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w400,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FastListMarkdownMathText extends StatelessWidget {
  final String data;
  final TextStyle textStyle;
  final Color borderColor;
  final Color cardBg;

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

  const _FastListMarkdownMathText({
    required this.data,
    required this.textStyle,
    required this.borderColor,
    required this.cardBg,
  });

  @override
  Widget build(BuildContext context) {
    final sanitized = QuillHelper.sanitizeMarkdownAndLatex(data.trim());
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
