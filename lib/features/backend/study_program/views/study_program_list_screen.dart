import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart'; // Import Model Classroom
import 'package:skulhub/utils/services/academy_service.dart'; // Import Service Academy
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
      controller = Get.find<StudyProgramListController>(tag: 'list');
    } else {
      controller = Get.put(StudyProgramListController(context: context), tag: 'list');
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
        Get.delete<StudyProgramListController>(tag: 'list', force: true);
      }
    });
    super.dispose();
  }

  // --- BOTTOM SHEET DAFTAR KELAS ---
  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle Drag
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: Theme.of(context).primaryColor, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    "Assigned Classes",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.2)),

              // FutureBuilder untuk fetch data kelas berdasarkan ID
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          "No classes assigned to this program.",
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
                                "Failed to load classes.",
                                style: TextStyle(color: Theme.of(context).colorScheme.error),
                              ),
                            );
                          }

                          List<ClassroomModel> classes = snapshot.data ?? [];

                          // Sorting: Pertama by Code, Kedua by Name
                          classes.sort((a, b) {
                            int codeCompare = (a.code ?? '').toLowerCase().compareTo((b.code ?? '').toLowerCase());
                            if (codeCompare != 0) return codeCompare;

                            return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                          });

                          if (classes.isEmpty) {
                            return Center(
                              child: Text(
                                "Class data not found.",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                            );
                          }

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 30, top: 10),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final classroom = classes[index];
                              final String className = classroom.name ?? 'Unknown Class';

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        className,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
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
        children: [
          const MobileAppbar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
            child: Row(
              children: [
                Expanded(child: _buildSearchWidget()),
                const SizedBox(width: 12),
                _buildTopMenu(isMobile: true),
              ],
            ),
          ),
          Expanded(child: Obx(() => _buildContentWidget())),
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
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    _buildDesktopHeader(),
                    Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                    Expanded(child: Obx(() => _buildContentWidget())),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP HEADER ---
  Widget _buildDesktopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('study_program').toTitleCase(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Manage and organize study programs",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(width: 280, child: _buildSearchWidget()),
              const SizedBox(width: 16),
              _buildTopMenu(isMobile: false),
            ],
          ),
        ],
      ),
    );
  }

  // --- SEARCH WIDGET ---
  Widget _buildSearchWidget() => TextField(
    controller: _searchTextController,
    onChanged: _onSearchTextChanged,
    style: Theme.of(context).textTheme.bodyMedium,
    decoration: InputDecoration(
      hintText: AppHelper.translate('search_here').toSentenceCase(),
      hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 14),
      prefixIcon: Icon(EvaIcons.searchOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: Theme.of(context).dividerColor.withOpacity(0.05),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      suffixIcon: _searchTextController.text.isNotEmpty
          ? IconButton(
              icon: Icon(EvaIcons.closeCircle, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              onPressed: () {
                _searchTextController.clear();
                controller.searchQuery.value = '';
                _debounceTimer?.cancel();
                controller.updateDisplayItems();
              },
            )
          : null,
    ),
  );

  // --- ADD NEW BUTTON ---
  Widget _buildTopMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: const StudyProgramFormScreen());
        if (result != null) await controller.refreshData();
      },
      builder: (isHovered) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(EvaIcons.plus, color: Colors.white),
            if (!isMobile) ...[
              const SizedBox(width: 6),
              Text(
                AppHelper.translate('add_new').toTitleCase(),
                style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        );
      },
      backgroundColor: primary,
      hoverColor: primary.withOpacity(0.8),
    );
  }

  // --- MAIN CONTENT ---
  Widget _buildContentWidget() {
    if (controller.isLoading.value) {
      return const Center(child: LoadingAnimationWidget());
    }

    if (controller.displayItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(EvaIcons.fileTextOutline, size: 56, color: Theme.of(context).primaryColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 20),
            Text(
              AppHelper.translate('no_study_programs').toSentenceCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, 100),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ResponsiveBuilder.isDesktop(context)) _buildDesktopTableHeader(),

          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.displayItems.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final program = controller.displayItems[index];
              return ResponsiveBuilder.isDesktop(context) ? _buildDesktopRow(program) : _buildMobileRow(program);
            },
          ),

          const SizedBox(height: 24),
          if (controller.hasMorePages.value)
            Center(
              child: DynamicButton(
                onTap: () {
                  SchedulerBinding.instance.addPostFrameCallback((_) {
                    controller.loadMore();
                  });
                },
                builder: (isHovered) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        EvaIcons.downloadOutline,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('load_more').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  );
                },
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              ),
            ),
        ],
      ),
    );
  }

  // --- DESKTOP TABLE HEADER ---
  Widget _buildDesktopTableHeader() {
    final style = TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), letterSpacing: 1.2);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('PROGRAM DETAILS', style: style)),
          Expanded(flex: 2, child: Text('SUBJECT', style: style)),
          Expanded(flex: 2, child: Text('AUTHOR', style: style)),
          SizedBox(
            width: 140,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('ACTIONS', style: style),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP ROW (MODERN TABLE) ---
  Widget _buildDesktopRow(StudyProgram program) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).primaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          // 1. PROGRAM DETAILS
          Expanded(
            flex: 3,
            child: Row(
              children: [
                _buildThumbnail(program.image, 48),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        program.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      // Wrap untuk Tahun Ajaran dan Info Kelas
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Text(
                            program.academicYear,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.5)),
                          ),
                          if (program.assignedClassIds.isNotEmpty)
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => _showClassesBottomSheet(context, program.assignedClassIds),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: primary.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: primary.withOpacity(0.15)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(EvaIcons.inboxOutline, size: 12, color: primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${program.assignedClassIds.length} Classes',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2. SUBJECT BADGE
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: program.subjectName != null && program.subjectName!.isNotEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        program.subjectName!,
                        style: TextStyle(color: primary, fontSize: 11, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  : Text('-', style: TextStyle(color: onSurface.withOpacity(0.3))),
            ),
          ),

          // 3. AUTHOR INFO
          Expanded(
            flex: 2,
            child: program.authorName != null && program.authorName!.isNotEmpty
                ? Text(
                    program.authorName!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.8)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Text('-', style: TextStyle(color: onSurface.withOpacity(0.3))),
          ),

          // 4. ACTIONS
          SizedBox(
            width: 140,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: EvaIcons.gridOutline,
                  color: primary,
                  tooltip: AppHelper.translate('curriculum').toTitleCase(),
                  onTap: () {
                    AppRoutes.pushGlobalScreen(child: StudyProgramCurriculumScreen(studyProgramId: program.id));
                  },
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  icon: EvaIcons.editOutline,
                  color: Colors.orange,
                  tooltip: AppHelper.translate('edit').toTitleCase(),
                  onTap: () async {
                    final result = await AppRoutes.pushGlobalScreen(child: StudyProgramFormScreen(studyProgramId: program.id));
                    if (result != null) await controller.refreshData();
                  },
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  icon: EvaIcons.trashOutline,
                  color: Colors.redAccent,
                  tooltip: AppHelper.translate('delete').toTitleCase(),
                  onTap: () => controller.deleteStudyProgram(program.id, context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- MOBILE ROW (COMPACT TILE) ---
  Widget _buildMobileRow(StudyProgram program) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).primaryColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(program.image, 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      program.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    // Wrap untuk Tahun Ajaran dan Info Kelas
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          program.academicYear,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.5)),
                        ),
                        if (program.assignedClassIds.isNotEmpty)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => _showClassesBottomSheet(context, program.assignedClassIds),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: primary.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: primary.withOpacity(0.15)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.inboxOutline, size: 12, color: primary),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${program.assignedClassIds.length} Classes',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              // Menu Popup Actions
              PopupMenuButton<String>(
                icon: Icon(EvaIcons.moreVerticalOutline, color: onSurface.withOpacity(0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (value) async {
                  if (value == 'curriculum') {
                    AppRoutes.pushGlobalScreen(child: StudyProgramCurriculumScreen(studyProgramId: program.id));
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
                        Icon(EvaIcons.gridOutline, size: 20, color: primary),
                        const SizedBox(width: 12),
                        Text(AppHelper.translate('curriculum').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(EvaIcons.editOutline, size: 20, color: Colors.orange),
                        const SizedBox(width: 12),
                        Text(AppHelper.translate('edit').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(EvaIcons.trashOutline, size: 20, color: Colors.redAccent),
                        const SizedBox(width: 12),
                        Text(AppHelper.translate('delete').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Info Box Mobile
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Subject
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "SUBJECT",
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                      ),
                      const SizedBox(height: 4),
                      program.subjectName != null && program.subjectName!.isNotEmpty
                          ? Text(
                              program.subjectName!,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : Text('-', style: TextStyle(color: onSurface.withOpacity(0.3))),
                    ],
                  ),
                ),
                // Author
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "AUTHOR",
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                      ),
                      const SizedBox(height: 4),
                      program.authorName != null && program.authorName!.isNotEmpty
                          ? Text(
                              program.authorName!,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                            )
                          : Text('-', style: TextStyle(color: onSurface.withOpacity(0.3))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- HELPER: THUMBNAIL (Bisa Gambar Asli / Icon Soft Color) ---
  Widget _buildThumbnail(String? imageUrl, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: imageUrl != null && imageUrl.isNotEmpty
            ? ImageWidget(
                imageUrl: imageUrl,
                width: size,
                height: size,
              )
            : Image.asset(
                'assets/images/raster/course_bg.webp',
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
      ),
    );
  }

  // --- HELPER: ACTION BUTTON (Untuk Desktop) ---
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
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}
