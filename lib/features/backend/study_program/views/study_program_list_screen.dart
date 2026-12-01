// study_program_list_screen.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import '../components/share_study_program_bottom_sheet.dart';
import '../controllers/study_program_list_controller.dart';
import 'study_program_curriculum_screen.dart';
import 'study_program_detail_screen.dart';
import 'study_program_form_screen.dart';

class StudyProgramListScreen extends StatefulWidget {
  const StudyProgramListScreen({super.key});

  @override
  State<StudyProgramListScreen> createState() => _StudyProgramListScreenState();
}

class _StudyProgramListScreenState extends State<StudyProgramListScreen> with SingleTickerProviderStateMixin {
  late StudyProgramListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;

  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late AnimationController _orbitAnimController;

  double _rotX = 0.35;
  double _rotY = -0.45;

  final RxBool _isSearchExpanded = false.obs;
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
      controller = Get.find<StudyProgramListController>(tag: 'list');
    } else {
      controller = Get.put(StudyProgramListController(context: context), tag: 'list');
    }
    _searchTextController = TextEditingController(text: controller.searchQuery.value);
    _orbitAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 320), () {
      controller.searchQuery.value = text;
      controller.updateDisplayItems();
    });
  }

  void _openPreviewDetail(StudyProgram program) {
    final defaultClassId = program.assignedClassIds.isNotEmpty ? program.assignedClassIds.first : 'preview';
    AppRoutes.pushGlobalScreen(
      child: StudyProgramDetailScreen(
        studyProgramId: program.id,
        classroomId: defaultClassId,
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    _orbitAnimController.dispose();
    _isFabVisible.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
        Get.delete<StudyProgramListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.08) : theme.dividerColor.withOpacity(0.1),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Remix.stack_line,
                      color: theme.primaryColor,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('assigned_classes'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${classIds.length} ${AppHelper.translate('classes')}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.disabledColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: theme.dividerColor.withOpacity(0.08), height: 1),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate('no_classes_assigned'),
                          style: TextStyle(
                            color: theme.disabledColor,
                            fontSize: 12,
                          ),
                        ),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: LoadingAnimationWidget());
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                AppHelper.translate('failed_to_load'),
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            );
                          }

                          List<ClassroomModel> classes = snapshot.data ?? [];
                          classes.sort(
                            (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
                          );
                          if (classes.isEmpty) {
                            return Center(
                              child: Text(
                                AppHelper.translate('data_not_found'),
                                style: TextStyle(
                                  color: theme.disabledColor,
                                  fontSize: 12,
                                ),
                              ),
                            );
                          }

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 24, top: 14),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.scaffoldBackgroundColor.withOpacity(0.55),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.dividerColor.withOpacity(0.07),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      EvaIcons.layersOutline,
                                      size: 15,
                                      color: theme.primaryColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        classes[index].name ?? AppHelper.translate('unknown'),
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;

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
                      onPressed: () async {
                        final result = await AppRoutes.pushGlobalScreen(
                          child: const StudyProgramFormScreen(),
                        );
                        if (result != null) await controller.refreshData();
                      },
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(EvaIcons.plus, size: 18),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Obx(() {
        final filteredList = controller.displayItems;
        int totalItems = controller.totalItems.value;
        int totalPages = (totalItems / controller.pageSize).ceil();
        if (totalPages == 0) totalPages = 1;

        int validPage = controller.currentPage.value;
        if (validPage > totalPages) validPage = totalPages;
        if (validPage < 1) validPage = 1;

        final isGridMode = controller.viewMode.value == 'grid';

        return SizedBox.expand(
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
              child: Column(
                children: [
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
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                isMobile ? 14 : 24,
                                16,
                                isMobile ? 14 : 24,
                                12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                                  if (controller.show3DHeader.value) ...[
                                    const SizedBox(height: 12),
                                    _buildCompact3DBanner(isMobile),
                                  ],
                                  const SizedBox(height: 12),
                                  _buildQuickFilterStrip(isMobile),
                                ],
                              ),
                            ),
                          ),
                          if (!isMobile && !isGridMode)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyTableHeaderDelegate(
                                height: 42.0,
                                child: _buildTableHeader(),
                              ),
                            ),
                          if (controller.isLoading.value)
                            const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(40),
                                child: LoadingAnimationWidget(),
                              ),
                            )
                          else if (filteredList.isEmpty)
                            SliverToBoxAdapter(child: _buildEmptyState())
                          else if (isGridMode)
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                isMobile ? 14 : 24,
                                4,
                                isMobile ? 14 : 24,
                                24,
                              ),
                              sliver: SliverGrid(
                                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: isMobile ? 500 : 360,
                                  mainAxisExtent: 196,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => _CompactProgram3DCard(
                                    program: filteredList[index],
                                    onPreviewDetail: () => _openPreviewDetail(filteredList[index]),
                                    onOpenCurriculum: () => AppRoutes.pushGlobalScreen(
                                      child: StudyProgramCurriculumScreen(
                                        studyProgramId: filteredList[index].id,
                                      ),
                                    ),
                                    onShare: () => ShareStudyProgramBottomSheet.show(
                                      context,
                                      studyProgram: filteredList[index],
                                      onShare: (teacher, subject, classIds) {
                                        controller.shareStudyProgram(
                                          sourceProgram: filteredList[index],
                                          targetTeacher: teacher,
                                          targetSubject: subject,
                                          selectedClassIds: classIds,
                                          context: context,
                                        );
                                      },
                                    ),
                                    onEdit: () async {
                                      final result = await AppRoutes.pushGlobalScreen(
                                        child: StudyProgramFormScreen(
                                          studyProgramId: filteredList[index].id,
                                        ),
                                      );
                                      if (result != null) {
                                        await controller.refreshData();
                                      }
                                    },
                                    onDelete: () => controller.deleteStudyProgram(
                                      filteredList[index].id,
                                      context,
                                    ),
                                    onShowClasses: () => _showClassesBottomSheet(
                                      context,
                                      filteredList[index].assignedClassIds,
                                    ),
                                  ),
                                  childCount: filteredList.length,
                                ),
                              ),
                            )
                          else
                            SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return isMobile
                                      ? _buildMobileRow(
                                          filteredList[index],
                                          index == filteredList.length - 1,
                                        )
                                      : _buildDesktopTableRow(
                                          filteredList[index],
                                        );
                                },
                                childCount: filteredList.length,
                              ),
                            ),
                          if (isMobile)
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: MediaQuery.of(context).padding.bottom + 36,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!(filteredList.isEmpty && !controller.isLoading.value))
                    _buildPaginationFooter(
                      totalItems,
                      validPage,
                      totalPages,
                      isMobile,
                    ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // =========================================================================
  // COMPACT MINIMALIST 3D TELEMETRY BANNER (ZERO OVERFLOW)
  // =========================================================================
  Widget _buildCompact3DBanner(bool isMobile) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.primaryColor;

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY += details.delta.dx * 0.012;
          _rotX = (_rotX - details.delta.dy * 0.012).clamp(-1.1, 1.1);
        });
      },
      child: Container(
        height: 86,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isDark ? const Color(0xFF141824) : primary.withOpacity(0.04),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.07) : primary.withOpacity(0.12),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _orbitAnimController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _ProgramHub3DCanvasPainter(
                        progress: _orbitAnimController.value,
                        rotX: _rotX,
                        rotY: _rotY,
                        nodeCount: math.min(10, math.max(3, controller.items.length)),
                        primaryColor: primary,
                        isDark: isDark,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 18,
                  vertical: 12,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildMetricPill(
                          icon: Remix.folders_line,
                          value: controller.totalProgramsCount.toString(),
                          label: AppHelper.translate('programs'),
                          color: primary,
                          isDark: isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricPill(
                          icon: Remix.book_open_line,
                          value: controller.uniqueSubjectsCount.toString(),
                          label: AppHelper.translate('subjects'),
                          color: const Color(0xFF10B981),
                          isDark: isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricPill(
                          icon: Remix.group_line,
                          value: controller.totalAssignedClassesCount.toString(),
                          label: AppHelper.translate('classes'),
                          color: const Color(0xFFF59E0B),
                          isDark: isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricPill(
                          icon: Remix.file_pdf_line,
                          value: controller.syllabusAttachedCount.toString(),
                          label: AppHelper.translate('syllabus'),
                          color: const Color(0xFFEC4899),
                          isDark: isDark,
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
    );
  }

  Widget _buildMetricPill({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 7),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // ONE-CLICK QUICK FILTER STRIP
  // =========================================================================
  Widget _buildQuickFilterStrip(bool isMobile) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildOneClickPill(
                  label: AppHelper.translate('all'),
                  icon: Remix.apps_2_line,
                  isSelected: !controller.hasActiveFilters,
                  onTap: controller.clearAllFilters,
                  primary: primary,
                ),
                const SizedBox(width: 6),
                ...controller.availableAcademicYears.take(3).map((year) {
                  final selected = controller.selectedYearFilter.value == year;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _buildOneClickPill(
                      label: year,
                      icon: Remix.calendar_line,
                      isSelected: selected,
                      onTap: () => controller.toggleYearQuickFilter(year),
                      primary: const Color(0xFF0EA5E9),
                    ),
                  );
                }),
                ...controller.filterSubjects.take(8).map((subject) {
                  final selected = controller.selectedSubjectFilter.value?.id == subject.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _buildOneClickPill(
                      label: subject.name ?? AppHelper.translate('subject'),
                      icon: Remix.book_2_line,
                      isSelected: selected,
                      onTap: () => controller.toggleSubjectQuickFilter(subject),
                      primary: primary,
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildViewModeBtn(
                icon: Remix.layout_grid_line,
                tooltip: AppHelper.translate('card_view'),
                isActive: controller.viewMode.value == 'grid',
                onTap: () => controller.viewMode.value = 'grid',
              ),
              _buildViewModeBtn(
                icon: Remix.table_line,
                tooltip: AppHelper.translate('table_view'),
                isActive: controller.viewMode.value == 'table',
                onTap: () => controller.viewMode.value = 'table',
              ),
              _buildViewModeBtn(
                icon: Remix.box_2_line,
                tooltip: AppHelper.translate('toggle_3d_view'),
                isActive: controller.show3DHeader.value,
                onTap: () => controller.show3DHeader.value = !controller.show3DHeader.value,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOneClickPill({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required Color primary,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? primary : theme.scaffoldBackgroundColor.withOpacity(0.65),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? primary : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11.5,
              color: isSelected ? Colors.white : theme.disabledColor,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewModeBtn({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isActive ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            icon,
            size: 13.5,
            color: isActive ? Colors.white : theme.disabledColor,
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('study_program').toTitleCase(),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppHelper.translate('manage_study_programs_desc_desktop'),
                style: TextStyle(fontSize: 12, color: theme.disabledColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        _buildDesktopSearchAndActions(),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final isAdmin = controller.user.value?.role == 'admin';
    final screenWidth = MediaQuery.of(context).size.width;

    return SizedBox(
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate('study_program').toTitleCase(),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate('manage_study_programs_desc_mobile'),
                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.searchOutline,
                    isActive: controller.searchQuery.value.isNotEmpty,
                    onTap: () => _isSearchExpanded.value = true,
                  ),
                  if (isAdmin) ...[
                    _buildHeaderCircleIconButton(
                      icon: EvaIcons.personOutline,
                      isActive: controller.selectedTeacherFilter.value != null,
                      onTap: () => TeacherSelectBottomSheet.show(
                        context,
                        selectedTeacher: controller.selectedTeacherFilter.value,
                        onTeacherSelected: (teacher) {
                          controller.selectedTeacherFilter.value = teacher;
                          controller.updateDisplayItems();
                        },
                      ),
                    ),
                  ],
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.bookOpenOutline,
                    isActive: controller.selectedSubjectFilter.value != null,
                    onTap: () => SubjectSelectBottomSheet.show(
                      context,
                      subjects: controller.filterSubjects,
                      selectedSubject: controller.selectedSubjectFilter.value,
                      onSubjectSelected: (subject) {
                        controller.selectedSubjectFilter.value = subject;
                        controller.updateDisplayItems();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          Obx(() {
            final isExpanded = _isSearchExpanded.value;
            return AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.fastOutSlowIn,
              top: 0,
              bottom: 0,
              left: isExpanded ? 0 : screenWidth,
              right: isExpanded ? 0 : -screenWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.primaryColor.withOpacity(0.3),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(
                      EvaIcons.searchOutline,
                      size: 16,
                      color: theme.primaryColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !isExpanded,
                        child: TextField(
                          controller: _searchTextController,
                          onChanged: _onSearchTextChanged,
                          decoration: InputDecoration(
                            hintText: AppHelper.translate('search_here').toSentenceCase(),
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: theme.disabledColor,
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    if (_searchTextController.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Icon(
                            EvaIcons.closeCircle,
                            size: 15,
                            color: theme.disabledColor,
                          ),
                        ),
                      ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        _isSearchExpanded.value = false;
                        FocusScope.of(context).unfocus();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Text(
                          AppHelper.translate('cancel'),
                          style: TextStyle(
                            color: theme.primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeaderCircleIconButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: theme.colorScheme.onSurface, size: 20),
          splashRadius: 18,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
        ),
        if (isActive)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.scaffoldBackgroundColor,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopSearchAndActions() {
    final theme = Theme.of(context);
    final isAdmin = controller.user.value?.role == 'admin';

    return Row(
      children: [
        SizedBox(
          height: 36,
          width: 200,
          child: TextField(
            controller: _searchTextController,
            onChanged: _onSearchTextChanged,
            decoration: AppDecoration.customInputDecoration(
              context,
              prefixIcon: Icon(
                EvaIcons.searchOutline,
                size: 15,
                color: theme.disabledColor,
              ),
              suffixIcon: (_searchTextController.text.isNotEmpty)
                  ? InkWell(
                      onTap: () {
                        _searchTextController.clear();
                        controller.searchQuery.value = '';
                        controller.updateDisplayItems();
                      },
                      child: Icon(
                        EvaIcons.closeCircle,
                        size: 14,
                        color: theme.disabledColor,
                      ),
                    )
                  : null,
              hintText: AppHelper.translate('search_here').toSentenceCase(),
            ),
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        if (isAdmin) ...[
          _buildFilterChipButton(
            hint: AppHelper.translate('teacher'),
            selectedName: controller.selectedTeacherFilter.value?.name,
            icon: EvaIcons.personOutline,
            onTap: () => TeacherSelectBottomSheet.show(
              context,
              selectedTeacher: controller.selectedTeacherFilter.value,
              onTeacherSelected: (teacher) {
                controller.selectedTeacherFilter.value = teacher;
                controller.updateDisplayItems();
              },
            ),
            onClear: () {
              controller.selectedTeacherFilter.value = null;
              controller.updateDisplayItems();
            },
          ),
          const SizedBox(width: 8),
        ],
        _buildFilterChipButton(
          hint: AppHelper.translate('subject'),
          selectedName: controller.selectedSubjectFilter.value?.name,
          icon: EvaIcons.bookOpenOutline,
          onTap: () => SubjectSelectBottomSheet.show(
            context,
            subjects: controller.filterSubjects,
            selectedSubject: controller.selectedSubjectFilter.value,
            onSubjectSelected: (subject) {
              controller.selectedSubjectFilter.value = subject;
              controller.updateDisplayItems();
            },
          ),
          onClear: () {
            controller.selectedSubjectFilter.value = null;
            controller.updateDisplayItems();
          },
        ),
        const SizedBox(width: 8),
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(
              child: const StudyProgramFormScreen(),
            );
            if (result != null) await controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, size: 15),
              const SizedBox(width: 5),
              Text(
                AppHelper.translate('add_new').toTitleCase(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChipButton({
    required String hint,
    required String? selectedName,
    required IconData icon,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    final theme = Theme.of(context);
    final isActive = selectedName != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? theme.primaryColor.withOpacity(0.25) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: isActive ? theme.primaryColor : theme.disabledColor,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                selectedName ?? hint,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? theme.primaryColor : theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: 5),
              InkWell(
                onTap: onClear,
                child: Icon(
                  EvaIcons.closeCircle,
                  size: 13.5,
                  color: theme.primaryColor,
                ),
              ),
            ] else ...[
              const SizedBox(width: 5),
              Icon(EvaIcons.chevronDown, size: 13.5, color: theme.disabledColor),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    final theme = Theme.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: theme.primaryColor,
            border: Border(
              bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: _tableCellHeader(
                    AppHelper.translate('program_details').toUpperCase(),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: _tableCellHeader(
                    AppHelper.translate('subject').toUpperCase(),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: _tableCellHeader(
                    AppHelper.translate('teacher').toUpperCase(),
                  ),
                ),
              ),
              SizedBox(
                width: 175,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _tableCellHeader(
                    AppHelper.translate('actions').toUpperCase(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableCellHeader(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildDesktopTableRow(StudyProgram program) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.primaryColor;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withOpacity(0.04)),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: theme.scaffoldBackgroundColor.withOpacity(0.4),
          onTap: () => _openPreviewDetail(program),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Row(
                      children: [
                        _buildThumbnail(program.image, 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                program.name,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: onSurface.withOpacity(0.95),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    program.academicYear,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                  if (program.assignedClassIds.isNotEmpty) ...[
                                    Container(
                                      width: 3,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: theme.disabledColor.withOpacity(0.5),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () => _showClassesBottomSheet(
                                        context,
                                        program.assignedClassIds,
                                      ),
                                      child: Text(
                                        '${program.assignedClassIds.length} ${AppHelper.translate('classes')}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Text(
                      (program.subjectName ?? '').isNotEmpty ? program.subjectName! : '-',
                      style: TextStyle(
                        color: onSurface.withOpacity(0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Row(
                      children: [
                        Icon(
                          EvaIcons.personOutline,
                          size: 13,
                          color: theme.disabledColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            (program.authorName ?? '').isNotEmpty ? program.authorName! : '-',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: onSurface.withOpacity(0.8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 175,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _buildActionButton(
                        icon: EvaIcons.eyeOutline,
                        color: const Color(0xFF0EA5E9),
                        tooltip: AppHelper.translate('view_details'),
                        onTap: () => _openPreviewDetail(program),
                      ),
                      const SizedBox(width: 5),
                      _buildActionButton(
                        icon: EvaIcons.gridOutline,
                        color: primary,
                        tooltip: AppHelper.translate('curriculum'),
                        onTap: () => AppRoutes.pushGlobalScreen(
                          child: StudyProgramCurriculumScreen(
                            studyProgramId: program.id,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      _buildActionButton(
                        icon: EvaIcons.shareOutline,
                        color: Colors.green,
                        tooltip: AppHelper.translate('share_label'),
                        onTap: () => ShareStudyProgramBottomSheet.show(
                          context,
                          studyProgram: program,
                          onShare: (teacher, subject, classIds) {
                            controller.shareStudyProgram(
                              sourceProgram: program,
                              targetTeacher: teacher,
                              targetSubject: subject,
                              selectedClassIds: classIds,
                              context: context,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 5),
                      _buildActionButton(
                        icon: EvaIcons.editOutline,
                        color: Colors.orange,
                        tooltip: AppHelper.translate('edit'),
                        onTap: () async {
                          final result = await AppRoutes.pushGlobalScreen(
                            child: StudyProgramFormScreen(
                              studyProgramId: program.id,
                            ),
                          );
                          if (result != null) await controller.refreshData();
                        },
                      ),
                      const SizedBox(width: 5),
                      _buildActionButton(
                        icon: EvaIcons.trashOutline,
                        color: Colors.redAccent,
                        tooltip: AppHelper.translate('delete'),
                        onTap: () => controller.deleteStudyProgram(program.id, context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileRow(StudyProgram program, bool isLastItem) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;

    return Container(
      margin: EdgeInsets.only(left: 14, right: 14, bottom: isLastItem ? 0 : 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openPreviewDetail(program),
            borderRadius: BorderRadius.circular(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThumbnail(program.image, 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        program.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 3,
                        children: [
                          Text(
                            program.academicYear,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.disabledColor,
                            ),
                          ),
                          if (program.assignedClassIds.isNotEmpty) ...[
                            Container(
                              width: 3,
                              height: 3,
                              decoration: BoxDecoration(
                                color: theme.disabledColor.withOpacity(0.5),
                                shape: BoxShape.circle,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(4),
                              onTap: () => _showClassesBottomSheet(
                                context,
                                program.assignedClassIds,
                              ),
                              child: Text(
                                '${program.assignedClassIds.length} ${AppHelper.translate('classes')}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Subject & Teacher Info Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: Row(
              children: [
                Icon(
                  EvaIcons.bookOpenOutline,
                  size: 12,
                  color: primary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    (program.subjectName ?? '').isNotEmpty ? program.subjectName! : '-',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withOpacity(0.8),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  EvaIcons.personOutline,
                  size: 12,
                  color: theme.disabledColor,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    (program.authorName ?? '').isNotEmpty ? program.authorName! : '-',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface.withOpacity(0.75),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // 1-Click Compact Action Bar (Preview, Curriculum, Share, Edit, Delete)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () => _openPreviewDetail(program),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          EvaIcons.eyeOutline,
                          size: 12.5,
                          color: Color(0xFF0EA5E9),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            AppHelper.translate('view'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF0EA5E9),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 4,
                child: InkWell(
                  onTap: () => AppRoutes.pushGlobalScreen(
                    child: StudyProgramCurriculumScreen(
                      studyProgramId: program.id,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(EvaIcons.gridOutline, size: 12.5, color: primary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            AppHelper.translate('curriculum'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _buildActionButton(
                icon: EvaIcons.shareOutline,
                color: Colors.green,
                tooltip: AppHelper.translate('share_label'),
                onTap: () => ShareStudyProgramBottomSheet.show(
                  context,
                  studyProgram: program,
                  onShare: (teacher, subject, classIds) {
                    controller.shareStudyProgram(
                      sourceProgram: program,
                      targetTeacher: teacher,
                      targetSubject: subject,
                      selectedClassIds: classIds,
                      context: context,
                    );
                  },
                ),
              ),
              const SizedBox(width: 5),
              _buildActionButton(
                icon: EvaIcons.editOutline,
                color: Colors.orange,
                tooltip: AppHelper.translate('edit'),
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(
                    child: StudyProgramFormScreen(studyProgramId: program.id),
                  );
                  if (result != null) await controller.refreshData();
                },
              ),
              const SizedBox(width: 5),
              _buildActionButton(
                icon: EvaIcons.trashOutline,
                color: Colors.redAccent,
                tooltip: AppHelper.translate('delete'),
                onTap: () => controller.deleteStudyProgram(program.id, context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(
    int totalItems,
    int validPage,
    int totalPages,
    bool isMobile,
  ) {
    final theme = Theme.of(context);
    if (isMobile && totalPages <= 1) return const SizedBox.shrink();

    String paginationText = totalPages > 1 ? '${AppHelper.translate('showing_records', args: [totalItems.toString()])} • ${AppHelper.translate('page_of', args: [validPage.toString(), totalPages.toString()])}' : AppHelper.translate('showing_records', args: [totalItems.toString()]);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 24,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(color: theme.dividerColor.withOpacity(0.06)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              paginationText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: theme.disabledColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (totalPages > 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildPageNavBtn(EvaIcons.arrowIosBack, validPage > 1, () {
                  controller.currentPage.value--;
                  controller.updateDisplayItems();
                }),
                const SizedBox(width: 6),
                if (!isMobile) _buildPageNumbers(validPage, totalPages),
                _buildPageNavBtn(
                  EvaIcons.arrowIosForward,
                  validPage < totalPages,
                  () {
                    controller.currentPage.value++;
                    controller.updateDisplayItems();
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPageNumbers(int validPage, int totalPages) {
    List<Widget> pageButtons = [];
    for (int i = 1; i <= totalPages; i++) {
      if (i == 1 || i == totalPages || (i >= validPage - 1 && i <= validPage + 1)) {
        pageButtons.add(_buildNumberBtn(i, i == validPage));
        pageButtons.add(const SizedBox(width: 4));
      } else if (i == validPage - 2 || i == validPage + 2) {
        pageButtons.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '...',
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
        pageButtons.add(const SizedBox(width: 4));
      }
    }
    return Row(mainAxisSize: MainAxisSize.min, children: pageButtons);
  }

  Widget _buildNumberBtn(int pageNumber, bool isActive) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: isActive
          ? null
          : () {
              controller.currentPage.value = pageNumber;
              controller.updateDisplayItems();
            },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            pageNumber.toString(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              color: isActive ? Colors.white : theme.disabledColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageNavBtn(IconData icon, bool enabled, VoidCallback onTap) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: enabled ? theme.cardColor : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? theme.dividerColor.withOpacity(0.15) : theme.dividerColor.withOpacity(0.05),
          ),
        ),
        child: Icon(
          icon,
          size: 15,
          color: enabled ? theme.colorScheme.onSurface.withOpacity(0.7) : theme.disabledColor.withOpacity(0.5),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              EvaIcons.inboxOutline,
              size: 44,
              color: theme.disabledColor.withOpacity(0.35),
            ),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate('no_study_programs_found'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.disabledColor,
              ),
            ),
            if (controller.hasActiveFilters) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: controller.clearAllFilters,
                icon: const Icon(Remix.filter_off_line, size: 14),
                label: Text(AppHelper.translate('reset_filters')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail(String? imageUrl, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(9),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: imageUrl != null && imageUrl.isNotEmpty
            ? ImageWidget(imageUrl: imageUrl, width: size, height: size)
            : Image.asset(
                'assets/images/raster/course_bg.webp',
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: color.withOpacity(0.16),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 15, color: color),
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// COMPACT MINIMALIST 3D STUDY PROGRAM CARD (WITH TEACHER NAME & PREVIEW)
// =========================================================================
class _CompactProgram3DCard extends StatefulWidget {
  final StudyProgram program;
  final VoidCallback onPreviewDetail;
  final VoidCallback onOpenCurriculum;
  final VoidCallback onShare;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onShowClasses;

  const _CompactProgram3DCard({
    required this.program,
    required this.onPreviewDetail,
    required this.onOpenCurriculum,
    required this.onShare,
    required this.onEdit,
    required this.onDelete,
    required this.onShowClasses,
  });

  @override
  State<_CompactProgram3DCard> createState() => _CompactProgram3DCardState();
}

class _CompactProgram3DCardState extends State<_CompactProgram3DCard> {
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  bool _isHovered = false;

  void _onHoverMove(PointerEvent event, Size size) {
    final dx = (event.localPosition.dx - size.width / 2) / (size.width / 2);
    final dy = (event.localPosition.dy - size.height / 2) / (size.height / 2);
    setState(() {
      _isHovered = true;
      _tiltY = (dx * 0.06).clamp(-0.08, 0.08);
      _tiltX = (-dy * 0.06).clamp(-0.08, 0.08);
    });
  }

  void _resetTilt() {
    setState(() {
      _isHovered = false;
      _tiltX = 0.0;
      _tiltY = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.primaryColor;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return MouseRegion(
          onHover: (e) => _onHoverMove(e, size),
          onExit: (_) => _resetTilt(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            transformAlignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateX(_tiltX)
              ..rotateY(_tiltY),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF151924) : theme.scaffoldBackgroundColor.withOpacity(0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isHovered ? primary.withOpacity(0.4) : theme.dividerColor.withOpacity(0.08),
              ),
            ),
            child: InkWell(
              onTap: widget.onPreviewDetail,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: Thumbnail + Title + Year & Classes
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: (widget.program.image ?? '').isNotEmpty
                              ? ImageWidget(
                                  imageUrl: widget.program.image,
                                  width: 42,
                                  height: 42,
                                )
                              : Image.asset(
                                  'assets/images/raster/course_bg.webp',
                                  width: 42,
                                  height: 42,
                                  fit: BoxFit.cover,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.program.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    widget.program.academicYear,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                  if (widget.program.assignedClassIds.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    InkWell(
                                      onTap: widget.onShowClasses,
                                      borderRadius: BorderRadius.circular(4),
                                      child: Text(
                                        '• ${widget.program.assignedClassIds.length} ${AppHelper.translate('classes')}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Middle Compact Metadata: Subject AND Teacher Name!
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: theme.cardColor.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: theme.dividerColor.withOpacity(0.05),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            EvaIcons.bookOpenOutline,
                            size: 12,
                            color: primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              (widget.program.subjectName ?? '').isNotEmpty ? widget.program.subjectName! : AppHelper.translate('unknown_subject'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurface.withOpacity(0.85),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            EvaIcons.personOutline,
                            size: 12,
                            color: theme.disabledColor,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              (widget.program.authorName ?? '').isNotEmpty ? widget.program.authorName! : AppHelper.translate('unknown_teacher'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                color: theme.colorScheme.onSurface.withOpacity(0.75),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Bottom 1-Click Action Row (Preview, Curriculum, Share, Edit, Delete)
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: InkWell(
                            onTap: widget.onPreviewDetail,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 30,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0EA5E9).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    EvaIcons.eyeOutline,
                                    size: 12.5,
                                    color: Color(0xFF0EA5E9),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      AppHelper.translate('view'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF0EA5E9),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          flex: 4,
                          child: InkWell(
                            onTap: widget.onOpenCurriculum,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 30,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    EvaIcons.gridOutline,
                                    size: 12.5,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      AppHelper.translate('curriculum'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        _buildQuickIconBtn(
                          icon: EvaIcons.shareOutline,
                          color: const Color(0xFF10B981),
                          tooltip: AppHelper.translate('share_label'),
                          onTap: widget.onShare,
                        ),
                        const SizedBox(width: 4),
                        _buildQuickIconBtn(
                          icon: EvaIcons.editOutline,
                          color: const Color(0xFFF59E0B),
                          tooltip: AppHelper.translate('edit'),
                          onTap: widget.onEdit,
                        ),
                        const SizedBox(width: 4),
                        _buildQuickIconBtn(
                          icon: EvaIcons.trashOutline,
                          color: Colors.redAccent,
                          tooltip: AppHelper.translate('delete'),
                          onTap: widget.onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickIconBtn({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
      ),
    );
  }
}

class _ProgramHub3DCanvasPainter extends CustomPainter {
  final double progress;
  final double rotX;
  final double rotY;
  final int nodeCount;
  final Color primaryColor;
  final bool isDark;

  _ProgramHub3DCanvasPainter({
    required this.progress,
    required this.rotX,
    required this.rotY,
    required this.nodeCount,
    required this.primaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.85, size.height * 0.5);
    const double focalLength = 240.0;
    final double baseRadius = math.min(size.height * 0.65, 64.0);
    final double angleOffset = progress * 2 * math.pi;

    Offset project(double x, double y, double z) {
      final cosY = math.cos(rotY + angleOffset * 0.4);
      final sinY = math.sin(rotY + angleOffset * 0.4);
      final x1 = x * cosY - z * sinY;
      final z1 = z * cosY + x * sinY;

      final cosX = math.cos(rotX);
      final sinX = math.sin(rotX);
      final y2 = y * cosX - z1 * sinX;
      final z2 = z1 * cosX + y * sinX;

      final scale = focalLength / (focalLength + z2 + 110);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = primaryColor.withOpacity(isDark ? 0.22 : 0.16);

    final Path ring1 = Path();
    const int segments = 40;
    for (int i = 0; i <= segments; i++) {
      final theta = (i / segments) * 2 * math.pi;
      final p1 = project(
        baseRadius * math.cos(theta),
        baseRadius * 0.25 * math.sin(theta),
        baseRadius * math.sin(theta),
      );
      if (i == 0) {
        ring1.moveTo(p1.dx, p1.dy);
      } else {
        ring1.lineTo(p1.dx, p1.dy);
      }
    }
    canvas.drawPath(ring1, ringPaint);

    final corePos = project(0, 0, 0);
    for (int i = 0; i < nodeCount; i++) {
      final phi = (i / nodeCount) * 2 * math.pi + angleOffset;
      final p = project(
        baseRadius * math.cos(phi),
        (i.isEven ? 1 : -1) * baseRadius * 0.25 * math.sin(phi),
        baseRadius * math.sin(phi),
      );
      canvas.drawLine(
        corePos,
        p,
        Paint()
          ..strokeWidth = 0.8
          ..color = primaryColor.withOpacity(0.22),
      );
      canvas.drawCircle(
        p,
        3.0,
        Paint()..color = primaryColor.withOpacity(0.75),
      );
    }

    canvas.drawCircle(
      corePos,
      5.0,
      Paint()..color = primaryColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgramHub3DCanvasPainter oldDelegate) => true;
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 42.0});
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: child);
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
