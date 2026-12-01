import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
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

  void _showDuplicateDialog() {
    String? targetYear;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppHelper.translate('duplicate_classes'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(
                    AppHelper.translate('duplicate_target_info', args: [controller.selectedClassrooms.length.toString()]),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        hint: Text(AppHelper.translate('select_target_year'), style: const TextStyle(fontSize: 13)),
                        value: targetYear,
                        icon: Icon(EvaIcons.chevronDown, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        items: controller.runningYears.map((year) {
                          return DropdownMenuItem(
                            value: year,
                            child: Text(year, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => targetYear = val),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (targetYear == null) {
                          AppSnackbar.warning(context, AppHelper.translate('target_year_required'));
                          return;
                        }
                        Navigator.pop(context);
                        controller.duplicateToYear(targetYear!);
                      },
                      child: Text(
                        AppHelper.translate('run_duplication'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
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
      appBar: AppBar(
        title: Text(AppHelper.translate("classrooms"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)), // Compact title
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
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      AppHelper.translate("classes_year_info", args: [controller.displayItems.length.toString(), controller.selectedRunningYear.value.toString()]),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Obx(
                        () => SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: controller.selectedClassrooms.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            activeColor: Theme.of(context).primaryColor,
                            onChanged: (bool? value) => controller.toggleSelectAll(value ?? false),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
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
        title: Text(AppHelper.translate("classroom_management"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100), // Sedikit dipersempit agar compact
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 16, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate("classrooms_overview"),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 16), // Smaller title
                            ),
                            const SizedBox(height: 2),
                            Obx(
                              () => Text(
                                AppHelper.translate("academic_year_info", args: [controller.selectedRunningYear.value.toString(), controller.displayItems.length.toString()]),
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Obx(
                              () => Checkbox(
                                value: controller.selectedClassrooms.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                activeColor: Theme.of(context).primaryColor,
                                onChanged: (bool? value) => controller.toggleSelectAll(value ?? false),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(width: 220, child: searchWidget()),
                            const SizedBox(width: 12),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.06)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- MODERN COMPACT SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 38, // Compact height
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        hintText: AppHelper.translate("search_class"),
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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

    return Wrap(
      spacing: 6, // Rapat
      children: [
        Obx(
          () => controller.selectedClassrooms.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isDuplicating.value,
                  onTap: _showDuplicateDialog,

                  backgroundColor: const Color(0xFF10B981), // Soft modern tint
                  hoverColor: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(10),
                  minimumSize: const Size(38, 45), // Compact
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.file_copy_2_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate("copy_count", args: [controller.selectedClassrooms.length.toString()]),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // Filter Tahun Ajaran Dropdown
        PopupMenuButton<String>(
          color: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 6,
          offset: const Offset(0, 42),
          onSelected: (year) {
            controller.selectedRunningYear.value = year;
          },
          itemBuilder: (context) {
            return controller.runningYears.map((year) {
              final isSelected = controller.selectedRunningYear.value == year;
              return PopupMenuItem<String>(
                value: year,
                height: 38,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      year,
                      style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12, color: isSelected ? primary : null),
                    ),
                    if (isSelected) Icon(EvaIcons.checkmarkCircle2, color: primary, size: 16),
                  ],
                ),
              );
            }).toList();
          },
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_line, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Obx(
                    () => Text(
                      controller.selectedRunningYear.value ?? AppHelper.translate("year"),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(EvaIcons.chevronDown, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ],
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const ClassroomFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(38, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_class"),
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
        return const Center(
          child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
        );
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(Remix.inbox_line, size: 40, color: Theme.of(context).dividerColor.withOpacity(0.4)),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate("no_classes_in_year", args: [controller.selectedRunningYear.value.toString()]),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 16 : 8, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.displayItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8), // Rapat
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
    return Obx(() {
      final isSelected = controller.selectedClassrooms.contains(classroom.id);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), // Compact padding
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.03) : Theme.of(context).cardColor, // Background lebih pure
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: isSelected,
                onChanged: (v) => controller.toggleSelection(classroom.id!),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1.5),
                activeColor: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            ImageWidget(
              imageUrl: classroom.image,
              height: 40, // Smaller avatar
              width: 40,
              borderRadius: 40,
              initial: AppHelper.getInitials(classroom.name),
              bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          classroom.name ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), // Ukuran pas
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                        ),
                        child: Text(
                          classroom.code ?? '-',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (institutionController.schoolSetting.value?.type == 'university')
                        Obx(() {
                          FacultyModel? faculty = controller.faculties.firstWhereOrNull((e) => e.id == classroom.facultyId);
                          return _buildSoftBadge(
                            icon: Remix.building_2_line,
                            text: faculty?.name ?? AppHelper.translate("no_faculty"),
                            color: Theme.of(context).primaryColor,
                          );
                        }),
                      if (institutionController.schoolSetting.value?.type == 'university')
                        Obx(() {
                          DepartmentModel? department = controller.departments.firstWhereOrNull((e) => e.id == classroom.departmentId);
                          return _buildSoftBadge(
                            icon: Remix.hotel_line,
                            text: department?.name ?? AppHelper.translate("no_department"),
                            color: Colors.orange.shade600,
                          );
                        }),
                      Obx(() {
                        TrackMajorModel? trackMajor = controller.trackMajors.firstWhereOrNull((e) => e.id == classroom.trackMajorId);
                        return _buildSoftBadge(
                          icon: EvaIcons.bookmarkOutline,
                          text: trackMajor?.name ?? AppHelper.translate("no_track_major"),
                          color: Colors.blue.shade600,
                        );
                      }),
                      Obx(() {
                        SectionModel? section = controller.sections.firstWhereOrNull((e) => e.id == classroom.sectionId);
                        return _buildSoftBadge(
                          icon: EvaIcons.keypadOutline,
                          text: section?.name ?? AppHelper.translate("no_section"),
                          color: Colors.teal.shade600,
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
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.35)),
                ),
                const SizedBox(height: 2),
                PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 6,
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
                          height: 38,
                          child: Row(
                            children: [
                              const Icon(EvaIcons.editOutline, size: 16, color: Colors.orange),
                              const SizedBox(width: 10),
                              Text(AppHelper.translate("edit"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          height: 38,
                          child: Row(
                            children: [
                              const Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("delete"),
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.redAccent),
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
    });
  }

  // --- HELPER UNTUK SOFT BADGE ---
  Widget _buildSoftBadge({required IconData icon, required String text, required Color color}) {
    if (text == AppHelper.translate("no_track_major") || text == AppHelper.translate("no_section") || text == AppHelper.translate("no_faculty") || text == AppHelper.translate("no_department")) return const SizedBox.shrink(); // Hide if empty to make it more compact

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06), // Sangat soft
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color), // Icon lebih kecil
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
