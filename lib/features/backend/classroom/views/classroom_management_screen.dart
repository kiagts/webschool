import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../controllers/classroom_list_controller.dart';
import 'classroom_form_screen.dart';

class ClassroomManagementScreen extends StatefulWidget {
  const ClassroomManagementScreen({super.key});

  @override
  State<ClassroomManagementScreen> createState() => _ClassroomManagementScreenState();
}

class _ClassroomManagementScreenState extends State<ClassroomManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late ClassroomListController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(ClassroomListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      controller.searchText.text = text;
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<ClassroomListController>();
    super.dispose();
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
      appBar: AppBar(
        title: const Text("Classroom Management", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      "Total ${controller.displayItems.length} Classrooms",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildMainContent()),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Classroom Management", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200), // Max Width Constraints
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Classrooms Overview",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Obx(
                              () => Text(
                                "Total ${controller.displayItems.length} active classrooms",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 260, child: searchWidget()),
                            const SizedBox(width: 16),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),

                  // Main Content
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- MODERN SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: "Search class...",
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchText.text = '';
                  controller.updateDisplayItems();
                },
              )
            : null,
      ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      children: [
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const ClassroomFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(40, 40),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  "Add Class",
                  style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --- MAIN CONTENT AREA (FLAT LIST) ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).dividerColor),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate('no_classrooms_found').toSentenceCase(),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 24 : kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.displayItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final classroom = controller.displayItems[index];
            return _buildCompactClassroomRow(classroom);
          },
        ),
      );
    });
  }

  // --- COMPACT CLASSROOM ROW ---
  Widget _buildCompactClassroomRow(ClassroomModel classroom) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ImageWidget(
            imageUrl: classroom.image,
            height: 48,
            width: 48,
            borderRadius: 48,
            initial: AppHelper.getInitials(classroom.name),
            bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      classroom.name ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      ),
                      child: Text(
                        classroom.code ?? '-',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Faculty Badge (Khusus Universitas)
                    if (institutionController.schoolSetting.value?.type == 'university')
                      Obx(() {
                        FacultyModel? faculty = controller.faculties.firstWhereOrNull((e) => e.id == classroom.facultyId);
                        return _buildSoftBadge(
                          icon: Remix.building_2_line,
                          text: faculty?.name ?? 'No Faculty',
                          color: Theme.of(context).primaryColor,
                        );
                      }),

                    // Department Badge (Khusus Universitas)
                    if (institutionController.schoolSetting.value?.type == 'university')
                      Obx(() {
                        DepartmentModel? department = controller.departments.firstWhereOrNull((e) => e.id == classroom.departmentId);
                        return _buildSoftBadge(
                          icon: Remix.hotel_line,
                          text: department?.name ?? 'No Department',
                          color: Colors.orange.shade700,
                        );
                      }),

                    // Track/Major Badge
                    Obx(() {
                      TrackMajorModel? trackMajor = controller.trackMajors.firstWhereOrNull((e) => e.id == classroom.trackMajorId);
                      return _buildSoftBadge(
                        icon: EvaIcons.bookmarkOutline,
                        text: trackMajor?.name ?? 'No Track/Major',
                        color: Colors.blue.shade700,
                      );
                    }),

                    // Section Badge
                    Obx(() {
                      SectionModel? section = controller.sections.firstWhereOrNull((e) => e.id == classroom.sectionId);
                      return _buildSoftBadge(
                        icon: EvaIcons.keypadOutline,
                        text: section?.name ?? 'No Section',
                        color: Colors.teal.shade700,
                      );
                    }),

                    // Study Year Badge
                    Obx(() {
                      StudyYearModel? studyYear = controller.studyYears.firstWhereOrNull((e) => e.id == classroom.studyYearId);
                      return _buildSoftBadge(
                        icon: EvaIcons.barChart2Outline,
                        text: studyYear?.name ?? 'No Study Year',
                        color: Colors.purple.shade600,
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text(
                classroom.runningYear ?? '-',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
              const SizedBox(height: 8),
              // Modern Action Popup Menu
              PopupMenuButton<String>(
                icon: Icon(EvaIcons.moreHorizontalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
                offset: const Offset(0, 30),
                onSelected: (value) async {
                  if (value == 'edit') {
                    await AppRoutes.pushGlobalScreen(child: ClassroomFormScreen(classroom: classroom));
                    await controller.refreshData();
                  } else if (value == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                      confirmText: AppHelper.translate('yes').toSentenceCase(),
                      cancelText: AppHelper.translate('cancel').toSentenceCase(),
                      onConfirm: () async {
                        bool success = await controller.deleteData(data: classroom, context: context);
                        if (success) {
                          AppSnackbar.success(context, AppHelper.translate('classroom_deleted').toSentenceCase());
                          await controller.refreshData();
                        }
                      },
                    );
                  }
                },
                itemBuilder: (context) {
                  final currentUser = Get.find<UserController>().userData.value;
                  List<PopupMenuItem<String>> menuItems = [];
                  if (currentUser?.role == 'admin') {
                    menuItems.addAll([
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(EvaIcons.editOutline, size: 18, color: Colors.orange),
                            const SizedBox(width: 12),
                            const Text('Edit', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(EvaIcons.trashOutline, size: 18, color: Colors.redAccent),
                            const SizedBox(width: 12),
                            const Text(
                              'Delete',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    ]);
                  }
                  return menuItems;
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- HELPER UNTUK SOFT BADGE ---
  Widget _buildSoftBadge({required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
