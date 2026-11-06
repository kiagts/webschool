import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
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
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

  // 🔹 PERBAIKAN: Subscription untuk sinkronisasi, bukan _debounceTimer
  StreamSubscription? _searchSub;

  final RxBool _isSearchExpanded = false.obs;
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // Color Palette
  final Color _bgScaffold = const Color(0xFFF9FAFC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<QuestionListController>(tag: 'list')) {
      controller = Get.find<QuestionListController>(tag: 'list');
    } else {
      controller = Get.put(QuestionListController(context: context), tag: 'list');
    }

    _searchCtrl = TextEditingController();

    // 🔹 PERBAIKAN: UI hanya mengupdate state controller, debounce ada di Controller
    _searchCtrl.addListener(() {
      if (controller.searchQuery.value != _searchCtrl.text) {
        controller.searchQuery.value = _searchCtrl.text;
      }
    });

    // 🔹 PERBAIKAN: Jika controller mereset query (misal saat enterGroup), UI harus bersih
    _searchSub = controller.searchQuery.listen((value) {
      if (value.isEmpty && _searchCtrl.text.isNotEmpty) {
        _searchCtrl.clear();
      }
    });
  }

  @override
  void dispose() {
    _searchSub?.cancel();
    _searchCtrl.dispose();
    _isFabVisible.dispose();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<QuestionListController>(tag: 'list')) {
        Get.delete<QuestionListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40.0),
                    child: FloatingActionButton(
                      mini: true,
                      onPressed: () => _showMobileCreateBottomSheet(context),
                      backgroundColor: _primarySoft,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      highlightElevation: 0,
                      focusElevation: 0,
                      hoverElevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(Remix.add_line, size: 18),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // MAIN CONTENT AREA
                Expanded(
                  child: NotificationListener<UserScrollNotification>(
                    onNotification: (notification) {
                      if (notification.direction == ScrollDirection.reverse) {
                        if (_isFabVisible.value) _isFabVisible.value = false;
                      } else if (notification.direction == ScrollDirection.forward) {
                        if (!_isFabVisible.value) _isFabVisible.value = true;
                      }
                      return false;
                    },
                    child: _buildContentScroll(isMobile: isMobile),
                  ),
                ),

                // FOOTER
                _buildFooter(isMobile),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS
  // ==========================================
  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    final isAdmin = controller.user?.role == 'admin';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('question_bank').toTitleCase(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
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
            if (isAdmin) ...[
              Obx(
                () => _buildFilterChipButton(
                  hint: AppHelper.translate('teacher') ?? 'Teacher',
                  selectedName: controller.selectedTeacher.value?.name,
                  icon: Remix.user_3_line,
                  onTap: () => TeacherSelectBottomSheet.show(
                    context,
                    selectedTeacher: controller.selectedTeacher.value,
                    onTeacherSelected: (teacher) {
                      controller.selectedTeacher.value = teacher;
                      controller.refreshData();
                    },
                  ),
                  onClear: () {
                    controller.selectedTeacher.value = null;
                    controller.refreshData();
                  },
                ),
              ),
              const SizedBox(width: 8),
            ],
            _buildTopMenuActions(isMobile: false),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final isAdmin = controller.user?.role == 'admin';
    final screenWidth = MediaQuery.of(context).size.width;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppHelper.translate('question_bank').toTitleCase(),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  children: [
                    _buildHeaderCleanIconButton(
                      icon: EvaIcons.searchOutline,
                      isActive: controller.searchQuery.value.isNotEmpty,
                      onTap: () => _isSearchExpanded.value = true,
                    ),
                    if (isAdmin) ...[
                      _buildHeaderCleanIconButton(
                        icon: EvaIcons.personOutline,
                        isActive: controller.selectedTeacher.value != null,
                        onTap: () => TeacherSelectBottomSheet.show(
                          context,
                          selectedTeacher: controller.selectedTeacher.value,
                          onTeacherSelected: (teacher) {
                            controller.selectedTeacher.value = teacher;
                            controller.refreshData();
                          },
                        ),
                      ),
                    ],
                    _buildTopMenuActions(isMobile: true),
                  ],
                ),
              ],
            ),
            _buildBreadcrumbs(),
          ],
        ),

        // Overlay: Form Search Slide-In
        Obx(() {
          final isExpanded = _isSearchExpanded.value;
          return AnimatedPositioned(
            duration: const Duration(milliseconds: 350),
            curve: Curves.fastOutSlowIn,
            top: 0,
            bottom: 0,
            left: isExpanded ? 0 : screenWidth,
            right: isExpanded ? 0 : -screenWidth,
            child: Container(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.primaryColor.withOpacity(0.3)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Remix.search_line, size: 16, color: theme.primaryColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: IgnorePointer(
                      ignoring: !isExpanded,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: AppHelper.translate('search_here').toSentenceCase(),
                          border: InputBorder.none,
                          isDense: true,
                          hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                        ),
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                      ),
                    ),
                  ),
                  if (_searchCtrl.text.isNotEmpty)
                    InkWell(
                      onTap: () {
                        // 🔹 PERBAIKAN: Cukup bersihkan controller text, listener akan menyinkronkan
                        _searchCtrl.clear();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(Remix.close_circle_fill, size: 16, color: theme.disabledColor),
                      ),
                    ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      _isSearchExpanded.value = false;
                      FocusScope.of(context).unfocus();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text(
                        AppHelper.translate('cancel') ?? "Cancel",
                        style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ==========================================
  // HEADER COMPONENTS
  // ==========================================
  Widget _buildBreadcrumbs() {
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Obx(() {
      List<Widget> trails = [];

      trails.add(
        InkWell(
          onTap: () => controller.goToBreadcrumb(-1),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: controller.breadcrumbs.isEmpty ? _primarySoft.withOpacity(0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.folder_2_fill, size: 12, color: _primarySoft),
                if (!isMobile || controller.breadcrumbs.isEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    'Root',
                    style: TextStyle(fontWeight: FontWeight.w600, color: _primarySoft, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

      int limit = isMobile ? 2 : controller.breadcrumbs.length;
      int startIdx = controller.breadcrumbs.length > limit ? controller.breadcrumbs.length - limit : 0;

      if (startIdx > 0) {
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(Remix.arrow_right_s_line, size: 12, color: Colors.grey.shade400),
          ),
        );
        trails.add(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              '...',
              style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        );
      }

      for (int i = startIdx; i < controller.breadcrumbs.length; i++) {
        bool isLast = i == controller.breadcrumbs.length - 1;
        trails.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(Remix.arrow_right_s_line, size: 12, color: Colors.grey.shade400),
          ),
        );
        trails.add(
          InkWell(
            onTap: isLast ? null : () => controller.goToBreadcrumb(i),
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isLast ? _primarySoft.withOpacity(0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                controller.breadcrumbs[i].title ?? 'Unknown',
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
        child: Row(children: trails),
      );
    });
  }

  Widget _buildSearchField({double? width}) {
    return SizedBox(
      width: width,
      height: 38,
      child: TextField(
        controller: _searchCtrl,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12),
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search_here').toSentenceCase(),
              prefixIcon: Icon(Remix.search_line, color: Theme.of(context).disabledColor, size: 16),
              borderRadius: 10,
            ).copyWith(
              isDense: true,
              suffixIcon: Obx(
                () => controller.searchQuery.value.isNotEmpty
                    ? IconButton(
                        iconSize: 14,
                        splashRadius: 20,
                        onPressed: () {
                          // 🔹 PERBAIKAN: Cukup bersihkan controller text
                          _searchCtrl.clear();
                        },
                        icon: Icon(Remix.close_circle_fill, color: Theme.of(context).disabledColor),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
      ),
    );
  }

  Widget _buildHeaderCleanIconButton({required IconData icon, required bool isActive, required VoidCallback onTap}) {
    final theme = Theme.of(context);

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: theme.colorScheme.onSurface, size: 22),
          splashRadius: 20,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
        ),
        if (isActive)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(color: theme.scaffoldBackgroundColor, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFilterChipButton({required String hint, required String? selectedName, required IconData icon, required VoidCallback onTap, required VoidCallback onClear}) {
    final theme = Theme.of(context);
    final isActive = selectedName != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isActive ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isActive ? theme.primaryColor : theme.disabledColor),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                selectedName ?? hint,
                style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? theme.primaryColor : theme.colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: 6),
              InkWell(
                onTap: onClear,
                child: Icon(Remix.close_circle_fill, size: 14, color: theme.primaryColor),
              ),
            ] else ...[
              const SizedBox(width: 6),
              Icon(Remix.arrow_down_s_line, size: 14, color: theme.disabledColor),
            ],
          ],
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
            if (controller.selectedQuestions.isNotEmpty)
              SizedBox(
                height: 36,
                child: DynamicButton(
                  onTap: () => controller.deleteBulk(),
                  backgroundColor: _dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Delete (${controller.selectedQuestions.length})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            if (controller.displayItems.isNotEmpty && !isMobile)
              InkWell(
                onTap: controller.toggleSelectAll,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(
                    color: allSelected ? _primarySoft.withOpacity(0.1) : Colors.white,
                    border: Border.all(color: allSelected ? _primarySoft.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.1)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    allSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                    size: 18,
                    color: allSelected ? _primarySoft : Theme.of(context).disabledColor,
                  ),
                ),
              ),

            if (!isMobile)
              PopupMenuButton<int>(
                tooltip: AppHelper.translate('add_new'),
                offset: const Offset(0, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                color: Colors.white,
                elevation: 4,
                onSelected: (value) async {
                  dynamic result;
                  if (value == 0) {
                    _showAddFolderDialog(context);
                  } else if (value == 1) {
                    result = await AppRoutes.pushGlobalScreen(child: QuestionFormScreen(initialGroup: controller.currentActiveGroup));
                  } else if (value == 2) {
                    result = await AppRoutes.pushGlobalScreen(child: QuestionImportScreen(initialGroup: controller.currentActiveGroup));
                  } else if (value == 3) {
                    result = await AppRoutes.pushGlobalScreen(child: AiQuestionCreationScreen(initialGroup: controller.currentActiveGroup));
                  }
                  if (result != null) await controller.refreshData();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 0,
                    child: Row(
                      children: [
                        const Icon(Remix.folder_add_fill, color: Color(0xFFFFB020), size: 16),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate("new_folder"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  PopupMenuDivider(color: Colors.grey.shade100),
                  PopupMenuItem(
                    value: 1,
                    child: Row(
                      children: [
                        Icon(Remix.quill_pen_line, color: _primarySoft, size: 16),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('add_new').toTitleCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 2,
                    child: Row(
                      children: [
                        const Icon(Remix.file_excel_2_line, color: Colors.teal, size: 16),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('import_excel').toTitleCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 3,
                    child: Row(
                      children: [
                        Icon(Remix.ri_robot_2_line, color: _primarySoft, size: 16),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('create_with_ai').toTitleCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _primarySoft,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: _primarySoft.withOpacity(0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.add_line, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("create_label"),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Remix.arrow_down_s_line, color: Colors.white, size: 14),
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
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: isMobile ? 12 : 16),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
          const SizedBox(height: 24),

          Obx(() {
            if (controller.isLoading.value && controller.displayItems.isEmpty && controller.currentGroups.isEmpty) {
              return const Center(
                child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
              );
            }

            if (controller.currentGroups.isEmpty && controller.displayItems.isEmpty && controller.searchQuery.value.isEmpty) {
              return _buildEmptyState();
            }

            return Column(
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
                      child: Text(AppHelper.translate("no_matches_found"), style: TextStyle(color: Colors.grey.shade500)),
                    ),
                  ),
                ],
              ],
            );
          }),

          if (isMobile) const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({required String title, required bool isMobile, required bool isFolder}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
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
              child: Icon(icon, size: 16, color: Theme.of(context).disabledColor),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFolderGrid(bool isMobile) {
    return Obx(() {
      int cols = isMobile ? controller.folderMobileCols.value : controller.folderDesktopCols.value;
      bool isGridMode = cols > 1;

      return MasonryGridView.count(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: cols,
        crossAxisSpacing: isMobile ? 12 : 16,
        mainAxisSpacing: isMobile ? 12 : 16,
        itemCount: controller.currentGroups.length,
        itemBuilder: (context, index) {
          final group = controller.currentGroups[index];
          return _FolderCardWidget(
            group: group,
            isGridMode: isGridMode,
            isAdmin: user?.role == 'admin' ?? false,
            borderColor: Theme.of(context).dividerColor.withOpacity(0.06),
            primaryColor: _primarySoft,
            onTap: () => controller.enterGroup(group),
            onAddQuestion: () async {
              final result = await AppRoutes.pushGlobalScreen(child: QuestionFormScreen(initialGroup: group));
              if (result != null) await controller.refreshData();
            },
            onEdit: () => _showAddFolderDialog(context, existingGroup: group),
            onMove: () => _showMoveGroupDialog(context, group),
            onDelete: () => controller.confirmDeleteGroup(group),
          );
        },
      );
    });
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
            borderColor: Theme.of(context).dividerColor.withOpacity(0.06),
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
    return Container(
      height: 300,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
            child: Icon(Remix.inbox_archive_line, size: 48, color: _primarySoft.withOpacity(0.5)),
          ),
          const SizedBox(height: 20),
          Text(
            AppHelper.translate("empty_folder"),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 8),
          Text(AppHelper.translate("no_questions_subfolders"), style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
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
      final theme = Theme.of(context);

      return Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Showing ${controller.displayItems.length} questions in this view',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.disabledColor),
            ),
            if (hasMore)
              SizedBox(
                height: 32,
                child: DynamicButton(
                  onTap: isLoading ? () {} : () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
                  backgroundColor: _primarySoft,
                  hoverColor: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading) const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget()) else const Icon(Remix.download_cloud_2_line, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        isLoading ? 'Loading...' : 'Load More',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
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
  void _showMobileCreateBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        return Container(
          padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 32),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              _buildBottomSheetOption(Remix.folder_add_fill, const Color(0xFFFFB020), "New Folder", () {
                Navigator.pop(context);
                _showAddFolderDialog(context);
              }),
              _buildBottomSheetOption(Remix.quill_pen_line, _primarySoft, AppHelper.translate('add_new').toTitleCase(), () async {
                Navigator.pop(context);
                final result = await AppRoutes.pushGlobalScreen(child: QuestionFormScreen(initialGroup: controller.currentActiveGroup));
                if (result != null) await controller.refreshData();
              }),
              _buildBottomSheetOption(Remix.file_excel_2_line, Colors.teal, AppHelper.translate('import_excel').toTitleCase(), () async {
                Navigator.pop(context);
                final result = await AppRoutes.pushGlobalScreen(child: QuestionImportScreen(initialGroup: controller.currentActiveGroup));
                if (result != null) await controller.refreshData();
              }),
              _buildBottomSheetOption(Remix.ri_robot_2_line, _primarySoft, AppHelper.translate('create_with_ai').toTitleCase(), () async {
                Navigator.pop(context);
                final result = await AppRoutes.pushGlobalScreen(child: AiQuestionCreationScreen(initialGroup: controller.currentActiveGroup));
                if (result != null) await controller.refreshData();
              }, isLast: true),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption(IconData icon, Color iconColor, String title, VoidCallback onTap, {bool isLast = false}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        margin: EdgeInsets.only(bottom: isLast ? 0 : 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 16),
            Text(
              title,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
            ),
            const Spacer(),
            Icon(Remix.arrow_right_s_line, size: 18, color: theme.disabledColor),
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
                          AppHelper.translate("explanation_label"),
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

  void _showAddFolderDialog(BuildContext context, {QuestionGroupModel? existingGroup}) async {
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

    if (!context.mounted) return;

    UserModel? selectedTeacher = initialTeacher;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              isEdit ? (AppHelper.translate("rename_folder") ?? "Edit Folder") : (AppHelper.translate("new_folder") ?? "New Folder"),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Theme.of(context).colorScheme.onSurface),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isAdmin) ...[
                      DropdownSearchFieldWidget<UserModel?>(
                        labelText: '${AppHelper.translate('teacher').toTitleCase()} (Opsional)',
                        hintText: 'Kosongkan untuk assign ke Admin',
                        selectedValue: selectedTeacher,
                        asyncItems: (filter) async {
                          List<UserModel?> data = [];
                          data.addAll(await UserService.getUserByType('teacher'));
                          data.sort((a, b) => (a?.name ?? '').compareTo((b?.name ?? '')));
                          return data;
                        },
                        itemAsString: (UserModel? item) => item?.name ?? '',
                        onChanged: (item) {
                          setState(() {
                            selectedTeacher = item;
                          });
                        },
                        compareFn: (i, s) => i?.id == s?.id,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      controller: nameCtrl,
                      autofocus: !isAdmin,
                      style: AppDecoration.inputTextStyle(context),
                      decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate("folder_name")),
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
                  AppHelper.translate("cancel"),
                  style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w500, fontSize: 13),
                ),
              ),
              DynamicButton(
                onTap: () {
                  final title = nameCtrl.text.trim();
                  if (title.isEmpty) return;

                  if (isEdit) {
                    controller.updateGroup(existingGroup.id, title, teacher: selectedTeacher);
                  } else {
                    controller.createGroup(title, teacher: selectedTeacher);
                  }
                  Navigator.pop(dialogCtx);
                },
                builder: (isHovered) => Text(
                  isEdit ? (AppHelper.translate("update") ?? "Update") : (AppHelper.translate("create_label") ?? "Create"),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13),
                ),
              ),
            ],
          );
        },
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
                            Text(
                              AppHelper.translate("root_home"),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                            ),
                            Text(AppHelper.translate("move_to_main_directory"), style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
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
                    child: Text(AppHelper.translate("no_other_folders"), style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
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
                          const Icon(Remix.folder_2_fill, color: Color(0xFF5B8DEF), size: 20),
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
              AppHelper.translate("cancel"),
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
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

class _FolderPalette {
  final Color bg;
  final Color border;
  final Color icon;
  const _FolderPalette({required this.bg, required this.border, required this.icon});
}

const List<_FolderPalette> _folderPalettes = [
  _FolderPalette(bg: Color(0xFFFFFBEB), border: Color(0xFFFDE68A), icon: Color(0xFFD97706)), // Soft Amber
  _FolderPalette(bg: Color(0xFFEEF2FF), border: Color(0xFFC7D2FE), icon: Color(0xFF4F46E5)), // Soft Indigo
  _FolderPalette(bg: Color(0xFFECFDF5), border: Color(0xFFA7F3D0), icon: Color(0xFF059669)), // Soft Emerald
  _FolderPalette(bg: Color(0xFFF0F9FF), border: Color(0xFFBAE6FD), icon: Color(0xFF0284C7)), // Soft Sky
  _FolderPalette(bg: Color(0xFFFAF5FF), border: Color(0xFFE9D5FF), icon: Color(0xFF9333EA)), // Soft Purple
  _FolderPalette(bg: Color(0xFFFFF1F2), border: Color(0xFFFECDD3), icon: Color(0xFFE11D48)), // Soft Rose
];

class _FolderCardWidget extends StatefulWidget {
  final QuestionGroupModel group;
  final bool isGridMode;
  final bool isAdmin;
  final Color borderColor;
  final Color primaryColor;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback? onAddQuestion;

  const _FolderCardWidget({
    required this.group,
    required this.isGridMode,
    required this.isAdmin,
    required this.borderColor,
    required this.primaryColor,
    required this.onTap,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
    this.onAddQuestion,
  });

  @override
  State<_FolderCardWidget> createState() => _FolderCardWidgetState();
}

class _FolderCardWidgetState extends State<_FolderCardWidget> {
  bool isHovered = false;

  _FolderPalette get _palette {
    final key = widget.group.title ?? widget.group.id;
    return _folderPalettes[key.hashCode.abs() % _folderPalettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = _palette;

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isHovered ? palette.bg.withOpacity(0.45) : theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHovered ? palette.icon.withOpacity(0.45) : widget.borderColor,
              width: 1,
            ),
            boxShadow: isHovered
                ? [
                    BoxShadow(
                      color: palette.icon.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: widget.isGridMode ? _buildGridLayout(theme, palette) : _buildListLayout(theme, palette),
        ),
      ),
    );
  }

  Widget _buildGridLayout(ThemeData theme, _FolderPalette palette) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border.withOpacity(0.6)),
                ),
                child: Icon(Remix.folder_2_fill, color: palette.icon, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                widget.group.title ?? 'Untitled',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 3),
              Text(
                widget.group.authorName ?? 'Unknown',
                style: TextStyle(
                  fontSize: 11,
                  color: theme.disabledColor,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.left,
              ),
            ],
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: _buildOptionsMenu(theme),
        ),
      ],
    );
  }

  Widget _buildListLayout(ThemeData theme, _FolderPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: palette.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border.withOpacity(0.6)),
            ),
            child: Icon(Remix.folder_2_fill, color: palette.icon, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.group.title ?? 'Untitled',
                  style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(Remix.user_3_line, size: 11, color: theme.disabledColor),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        widget.group.authorName ?? 'Unknown Author',
                        style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AnimatedOpacity(
            opacity: (!ResponsiveBuilder.isDesktop(context) || isHovered) ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: _buildOptionsMenu(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionsMenu(ThemeData theme) {
    return PopupMenuButton<String>(
      icon: Icon(Remix.more_2_fill, color: theme.disabledColor.withOpacity(0.7), size: 18),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
      tooltip: "Options",
      onSelected: (value) {
        if (value == 'add_question') widget.onAddQuestion?.call();
        if (value == 'edit') widget.onEdit();
        if (value == 'move') widget.onMove();
        if (value == 'delete') widget.onDelete();
      },
      itemBuilder: (context) => [
        if (widget.onAddQuestion != null)
          PopupMenuItem(
            value: 'add_question',
            child: Row(
              children: [
                Icon(Remix.add_circle_line, size: 16, color: widget.primaryColor),
                const SizedBox(width: 10),
                Text(AppHelper.translate("add_question") ?? "Tambah Soal", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Remix.edit_box_line, size: 16, color: widget.primaryColor),
              const SizedBox(width: 10),
              Text(AppHelper.translate("rename_label"), style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'move',
          child: Row(
            children: [
              const Icon(Remix.folder_transfer_line, size: 16),
              const SizedBox(width: 10),
              Text(AppHelper.translate("move_folder"), style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Remix.delete_bin_4_line, size: 16, color: Colors.redAccent),
              const SizedBox(width: 10),
              Text(AppHelper.translate("delete_label"), style: const TextStyle(fontSize: 13, color: Colors.redAccent)),
            ],
          ),
        ),
      ],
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

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: widget.isSelected ? widget.primaryColor.withOpacity(0.02) : Theme.of(context).cardColor,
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
                          color: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        ),
                        child: Text(
                          QuestionModel.questionTypeText(widget.question.questionType) ?? '',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: (isHovered || widget.isMobile) ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: PopupMenuButton<String>(
                      icon: Icon(Remix.more_2_fill, color: Theme.of(context).disabledColor, size: 18),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                      tooltip: "Options",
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
                              Icon(Remix.edit_box_line, size: 16, color: widget.primaryColor),
                              const SizedBox(width: 10),
                              Text(AppHelper.translate("edit"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'move',
                          child: Row(
                            children: [
                              const Icon(Remix.folder_transfer_line, size: 16),
                              const SizedBox(width: 10),
                              Text(AppHelper.translate("move_to_folder"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Remix.delete_bin_4_line, size: 16, color: Colors.red.shade400),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("delete_label"),
                                style: const TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.w500),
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
              Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMetaTag(Remix.medal_line, '${widget.question.mark} Marks', const Color(0xFFF6C23E)),
                  Icon(Remix.arrow_right_s_line, size: 16, color: Theme.of(context).disabledColor.withOpacity(0.5)),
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
