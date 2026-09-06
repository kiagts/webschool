// study_program_list_screen.dart
import 'dart:async';
import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/share_study_program_bottom_sheet.dart';
import '../controllers/study_program_list_controller.dart';
import 'study_program_form_screen.dart';
import 'study_program_curriculum_screen.dart';

class StudyProgramListScreen extends StatefulWidget {
  const StudyProgramListScreen({super.key});

  @override
  State<StudyProgramListScreen> createState() => _StudyProgramListScreenState();
}

class _StudyProgramListScreenState extends State<StudyProgramListScreen> {
  late StudyProgramListController controller;
  UserModel? get user => Get.find<UserController>().userData.value;

  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  // State Kontrol Performa Tinggi (Tanpa SetState)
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
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      controller.searchQuery.value = text;
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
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
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: theme.colorScheme.primary, size: 18),
                  const SizedBox(width: 10),
                  Text(AppHelper.translate('assigned_classes'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14)),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: theme.dividerColor.withOpacity(0.06), height: 1),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(AppHelper.translate('no_classes_assigned'), style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: LoadingAnimationWidget());
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(AppHelper.translate('failed_to_load'), style: TextStyle(color: theme.colorScheme.error, fontSize: 12)),
                            );
                          }

                          List<ClassroomModel> classes = snapshot.data ?? [];
                          classes.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
                          if (classes.isEmpty) {
                            return Center(
                              child: Text(AppHelper.translate('data_not_found'), style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                            );
                          }

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 30, top: 16),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: theme.cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: theme.primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(classes[index].name ?? AppHelper.translate('unknown'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 12)),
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
                    // Padding ditambahkan agar posisi FAB sedikit ke atas dan tidak tertimpa sticky footer
                    padding: const EdgeInsets.only(bottom: 40.0),
                    child: FloatingActionButton(
                      mini: true,
                      onPressed: () async {
                        final result = await AppRoutes.pushGlobalScreen(child: const StudyProgramFormScreen());
                        if (result != null) await controller.refreshData();
                      },
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      highlightElevation: 0,
                      focusElevation: 0,
                      hoverElevation: 0,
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

        return Container(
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
                              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 20),
                              child: isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                            ),
                          ),
                          if (!isMobile)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyTableHeaderDelegate(
                                height: 44.0,
                                child: _buildTableHeader(),
                              ),
                            ),
                          if (controller.isLoading.value)
                            const SliverToBoxAdapter(
                              child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
                            )
                          else if (filteredList.isEmpty)
                            SliverToBoxAdapter(child: _buildEmptyState())
                          else
                            SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return isMobile ? _buildMobileRow(filteredList[index], index == filteredList.length - 1) : _buildDesktopTableRow(filteredList[index]);
                                },
                                childCount: filteredList.length,
                              ),
                            ),
                          // Jarak bawah saat discroll di mobile agar item terakhir tidak menempel banget dengan bagian bawah/FAB
                          if (isMobile) SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.bottom)),
                        ],
                      ),
                    ),
                  ),
                  // Sticky Footer untuk Desktop & Mobile
                  if (!(filteredList.isEmpty && !controller.isLoading.value)) _buildPaginationFooter(totalItems, validPage, totalPages, isMobile),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('study_program').toTitleCase(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate('manage_study_programs_desc_desktop'), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 24),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate('study_program').toTitleCase(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(AppHelper.translate('manage_study_programs_desc_mobile'), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                  ],
                ),
              ),
              Row(
                children: [
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.searchOutline,
                    isActive: controller.searchQuery.value.isNotEmpty,
                    onTap: () => _isSearchExpanded.value = true,
                  ),
                  const SizedBox(width: 4),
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
                    const SizedBox(width: 4),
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
                    Icon(EvaIcons.searchOutline, size: 16, color: theme.primaryColor),
                    const SizedBox(width: 10),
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
                            hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                          ),
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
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
                          child: Icon(EvaIcons.closeCircle, size: 16, color: theme.disabledColor),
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
                          AppHelper.translate('cancel'),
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
      ),
    );
  }

  Widget _buildHeaderCircleIconButton({required IconData icon, required bool isActive, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    final finalColor = theme.colorScheme.onSurface;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: finalColor, size: 22),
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

  Widget _buildDesktopSearchAndActions() {
    final theme = Theme.of(context);
    final isAdmin = controller.user.value?.role == 'admin';

    return Row(
      children: [
        SizedBox(
          height: 38,
          width: 200,
          child: TextField(
            controller: _searchTextController,
            onChanged: _onSearchTextChanged,
            decoration: AppDecoration.customInputDecoration(
              context,
              prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: theme.disabledColor),
              suffixIcon: (_searchTextController.text.isNotEmpty)
                  ? InkWell(
                      onTap: () {
                        _searchTextController.clear();
                        controller.searchQuery.value = '';
                        controller.updateDisplayItems();
                      },
                      child: Icon(EvaIcons.closeCircle, size: 14, color: theme.disabledColor),
                    )
                  : null,
              hintText: AppHelper.translate('search_here').toSentenceCase(),
            ),
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
          ),
        ),
        const SizedBox(width: 10),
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
        const SizedBox(width: 10),
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const StudyProgramFormScreen());
            if (result != null) await controller.refreshData();
          },
          builder: (isHovered) => Row(
            spacing: 6,
            children: [
              const Icon(EvaIcons.plus, size: 16),
              Text(AppHelper.translate('add_new').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
            ],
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
                child: Icon(EvaIcons.closeCircle, size: 14, color: theme.primaryColor),
              ),
            ] else ...[
              const SizedBox(width: 6),
              Icon(EvaIcons.chevronDown, size: 14, color: theme.disabledColor),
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
            border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader(AppHelper.translate('program_details').toUpperCase())),
              ),
              Expanded(
                flex: 2,
                child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader(AppHelper.translate('subject').toUpperCase())),
              ),
              Expanded(
                flex: 2,
                child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader(AppHelper.translate('author').toUpperCase())),
              ),
              SizedBox(
                width: 140, // PERBAIKAN: Diperlebar menjadi 140 agar tidak overflow
                child: Align(alignment: Alignment.centerRight, child: _tableCellHeader(AppHelper.translate('actions').toUpperCase())),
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
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.5),
    );
  }

  Widget _buildDesktopTableRow(StudyProgram program) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.primaryColor;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.04))),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: theme.scaffoldBackgroundColor.withOpacity(0.4),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Row(
                      children: [
                        _buildThumbnail(program.image, 36),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                program.name,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.9)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    program.academicYear,
                                    style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w400),
                                  ),
                                  if (program.assignedClassIds.isNotEmpty) ...[
                                    Container(
                                      width: 3,
                                      height: 3,
                                      decoration: BoxDecoration(color: theme.disabledColor.withOpacity(0.5), shape: BoxShape.circle),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () => _showClassesBottomSheet(context, program.assignedClassIds),
                                      child: Text(
                                        '${program.assignedClassIds.length} ${AppHelper.translate('classes')}',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: primary),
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
                    child: program.subjectName != null && program.subjectName!.isNotEmpty
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              program.subjectName!,
                              style: TextStyle(color: onSurface.withOpacity(0.7), fontSize: 12, fontWeight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        : Text('-', style: TextStyle(color: theme.disabledColor)),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: program.authorName != null && program.authorName!.isNotEmpty
                        ? Text(
                            program.authorName!,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: onSurface.withOpacity(0.7)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        : Text('-', style: TextStyle(color: theme.disabledColor)),
                  ),
                ),
                SizedBox(
                  width: 140, // PERBAIKAN: Diperlebar menjadi 140 agar cukup untuk 4 tombol
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _buildActionButton(
                        icon: EvaIcons.gridOutline,
                        color: primary,
                        tooltip: AppHelper.translate('curriculum'),
                        onTap: () => AppRoutes.pushGlobalScreen(child: StudyProgramCurriculumScreen(studyProgramId: program.id)),
                      ),
                      const SizedBox(width: 6),
                      // TOMBOL SHARE BARU
                      _buildActionButton(
                        icon: EvaIcons.shareOutline,
                        color: Colors.green,
                        tooltip: 'Share',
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
                      const SizedBox(width: 6),
                      _buildActionButton(
                        icon: EvaIcons.editOutline,
                        color: Colors.orange,
                        tooltip: AppHelper.translate('edit'),
                        onTap: () async {
                          final result = await AppRoutes.pushGlobalScreen(child: StudyProgramFormScreen(studyProgramId: program.id));
                          if (result != null) await controller.refreshData();
                        },
                      ),
                      const SizedBox(width: 6),
                      _buildActionButton(icon: EvaIcons.trashOutline, color: Colors.redAccent, tooltip: AppHelper.translate('delete'), onTap: () => controller.deleteStudyProgram(program.id, context)),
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
      margin: EdgeInsets.only(left: 16, right: 16, bottom: isLastItem ? 0 : 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(program.image, 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      program.name,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.9)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          program.academicYear,
                          style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w400),
                        ),
                        if (program.assignedClassIds.isNotEmpty) ...[
                          Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(color: theme.disabledColor.withOpacity(0.5), shape: BoxShape.circle),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: () => _showClassesBottomSheet(context, program.assignedClassIds),
                            child: Text(
                              '${program.assignedClassIds.length} ${AppHelper.translate('classes')}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: primary),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: theme.disabledColor),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
                onSelected: (value) async {
                  if (value == 'curriculum') {
                    AppRoutes.pushGlobalScreen(child: StudyProgramCurriculumScreen(studyProgramId: program.id));
                  } else if (value == 'share') {
                    // TAMPILKAN BOTTOM SHEET SHARE
                    ShareStudyProgramBottomSheet.show(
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
                    );
                  } else if (value == 'edit') {
                    final result = await AppRoutes.pushGlobalScreen(child: StudyProgramFormScreen(studyProgramId: program.id));
                    if (result != null) await controller.refreshData();
                  } else if (value == 'delete') {
                    await controller.deleteStudyProgram(program.id, context);
                  }
                },
                itemBuilder: (BuildContext context) => [
                  PopupMenuItem<String>(
                    value: 'curriculum',
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                          child: Icon(EvaIcons.gridOutline, size: 14, color: primary),
                        ),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('curriculum'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  // MENU SHARE BARU
                  PopupMenuItem<String>(
                    value: 'share',
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.green.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(EvaIcons.shareOutline, size: 14, color: Colors.green),
                        ),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate("share_label"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.orange.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(EvaIcons.editOutline, size: 14, color: Colors.orange),
                        ),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('edit'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(EvaIcons.trashOutline, size: 14, color: Colors.redAccent),
                        ),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate('delete'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 12, color: theme.disabledColor),
                    const SizedBox(width: 6),
                    program.subjectName != null && program.subjectName!.isNotEmpty
                        ? Text(
                            program.subjectName!,
                            style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7), fontSize: 11, fontWeight: FontWeight.w500),
                            maxLines: 1,
                          )
                        : Text('-', style: TextStyle(color: theme.disabledColor)),
                  ],
                ),
                Row(
                  children: [
                    Icon(EvaIcons.personOutline, size: 12, color: theme.disabledColor),
                    const SizedBox(width: 6),
                    program.authorName != null && program.authorName!.isNotEmpty
                        ? Text(
                            program.authorName!,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface.withOpacity(0.7)),
                          )
                        : Text('-', style: TextStyle(color: theme.disabledColor)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(int totalItems, int validPage, int totalPages, bool isMobile) {
    final theme = Theme.of(context);

    if (isMobile && totalPages <= 1) return const SizedBox.shrink();

    String paginationText = totalPages > 1 ? '${AppHelper.translate('showing_records', args: [totalItems.toString()])} • ${AppHelper.translate('page_of', args: [validPage.toString(), totalPages.toString()])}' : AppHelper.translate('showing_records', args: [totalItems.toString()]);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, // Teks Kiri - Tombol Kanan
        children: [
          // Teks Showing (Kiri)
          Expanded(
            child: Text(
              paginationText,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.disabledColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),

          // Tombol Navigasi / Pagination (Kanan)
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
                // if (isMobile)
                //   Padding(
                //     padding: const EdgeInsets.symmetric(horizontal: 10),
                //     child: Text('$validPage / $totalPages', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                //   ),
                // const SizedBox(width: 6),
                _buildPageNavBtn(EvaIcons.arrowIosForward, validPage < totalPages, () {
                  controller.currentPage.value++;
                  controller.updateDisplayItems();
                }),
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
              style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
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
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? theme.primaryColor : Colors.transparent),
        ),
        child: Center(
          child: Text(
            pageNumber.toString(),
            style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? Colors.white : theme.disabledColor),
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
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled ? theme.cardColor : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: enabled ? theme.dividerColor.withOpacity(0.15) : theme.dividerColor.withOpacity(0.05)),
        ),
        child: Icon(icon, size: 16, color: enabled ? theme.colorScheme.onSurface.withOpacity(0.7) : theme.disabledColor.withOpacity(0.5)),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate('no_study_programs_found'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail(String? imageUrl, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: imageUrl != null && imageUrl.isNotEmpty ? ImageWidget(imageUrl: imageUrl, width: size, height: size) : Image.asset('assets/images/raster/course_bg.webp', width: size, height: size, fit: BoxFit.cover),
      ),
    );
  }

  Widget _buildActionButton({required IconData icon, required Color color, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: color.withOpacity(0.15),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 44.0});
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
