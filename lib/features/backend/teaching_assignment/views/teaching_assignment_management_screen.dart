import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_form_screen.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:badges/badges.dart' as badges;

import '../components/classroom_picker_dialog.dart';
import '../components/subject_picker_dialog.dart';
import '../components/teacher_picker_dialog.dart';
import '../controllers/teaching_assignment_list_controller.dart';

class TeachingAssignmentManagementScreen extends StatefulWidget {
  const TeachingAssignmentManagementScreen({super.key});

  @override
  State<TeachingAssignmentManagementScreen> createState() => _TeachingAssignmentManagementScreenState();
}

class _TeachingAssignmentManagementScreenState extends State<TeachingAssignmentManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late TeachingAssignmentListController controller;

  // Key untuk memanggil Filter Menu dari Dynamic Button
  final GlobalKey<PopupMenuButtonState<String>> _filterMenuKey = GlobalKey<PopupMenuButtonState<String>>();

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(TeachingAssignmentListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      controller.searchQuery.value = text;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<TeachingAssignmentListController>();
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
        title: Text(AppHelper.translate("assignments_label"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
                      "${controller.totalAssignments.value} Records",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
                  _buildActiveFilterChips(),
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
        title: Text(AppHelper.translate("teaching_assignments"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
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
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate("assignments_overview"),
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                const SizedBox(height: 2),
                                Obx(
                                  () => Text(
                                    "Showing ${controller.totalAssignments.value} teaching records",
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                SizedBox(width: 220, child: searchWidget()),
                                const SizedBox(width: 12),
                                topMenu(),
                              ],
                            ),
                          ],
                        ),
                        _buildActiveFilterChips(),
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
    height: 38,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        hintText: "Search teacher, subject...",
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
                  controller.searchQuery.value = '';
                  controller.refreshData();
                },
              )
            : null,
      ),
    ),
  );

  // --- ACTIVE FILTER CHIPS ---
  Widget _buildActiveFilterChips() {
    return Obx(() {
      List<Widget> chips = [];

      if (controller.selectedClassroom.value != null) {
        chips.add(
          _filterChip('Class: ${controller.selectedClassroom.value!.name}', () {
            controller.selectedClassroom.value = null;
            controller.refreshData();
          }),
        );
      }
      if (controller.selectedSubject.value != null) {
        chips.add(
          _filterChip('Subject: ${controller.selectedSubject.value!.name}', () {
            controller.selectedSubject.value = null;
            controller.refreshData();
          }),
        );
      }
      if (controller.selectedTeacher.value != null) {
        chips.add(
          _filterChip('Teacher: ${controller.selectedTeacher.value!.name}', () {
            controller.selectedTeacher.value = null;
            controller.refreshData();
          }),
        );
      }

      if (chips.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: chips,
        ),
      );
    });
  }

  Widget _filterChip(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).primaryColor),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onRemove,
            child: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).primaryColor),
          ),
        ],
      ),
    );
  }

  // --- TOP MENU BUTTONS & SOFT FILTER POPUP ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 6,
      children: [
        Obx(
          () => badges.Badge(
            showBadge: controller.selectedTeacher.value != null || controller.selectedSubject.value != null || controller.selectedClassroom.value != null,
            badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary, padding: const EdgeInsets.all(4)),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Hidden Popup Menu
                PopupMenuButton<String>(
                  key: _filterMenuKey,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 8,
                  offset: const Offset(0, 50),
                  onSelected: (value) async {
                    if (value == 'classroom') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => ClassroomPickerDialog(
                          selectedClassroom: controller.selectedClassroom,
                          onClassroomSelected: (c) {
                            controller.selectedClassroom.value = c;
                            controller.refreshData();
                          },
                        ),
                      );
                    } else if (value == 'subject') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => SubjectPickerDialog(
                          selectedSubject: controller.selectedSubject,
                          onSubjectSelected: (s) {
                            controller.selectedSubject.value = s;
                            controller.refreshData();
                          },
                        ),
                      );
                    } else if (value == 'teacher') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => TeacherPickerDialog(
                          selectedTeacher: controller.selectedTeacher,
                          onTeacherSelected: (t) {
                            controller.selectedTeacher.value = t;
                            controller.refreshData();
                          },
                        ),
                      );
                    } else if (value == 'reset') {
                      if (controller.selectedSubject.value != null || controller.selectedClassroom.value != null || controller.selectedTeacher.value != null) {
                        controller.selectedSubject.value = null;
                        controller.selectedClassroom.value = null;
                        controller.selectedTeacher.value = null;
                        controller.refreshData();
                      }
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'classroom',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.layoutOutline, size: 16, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_class"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'subject',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.bookOpenOutline, size: 16, color: controller.selectedSubject.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_subject"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedSubject.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'teacher',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.personOutline, size: 16, color: controller.selectedTeacher.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_teacher"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedTeacher.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor),
                    PopupMenuItem(
                      value: 'reset',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: const Icon(EvaIcons.refreshOutline, size: 16, color: Colors.redAccent),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("reset_filters"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: const SizedBox(width: 1, height: 1), // Invisible trigger
                ),

                // Visible Dynamic Button
                DynamicButton(
                  onTap: () {
                    _filterMenuKey.currentState?.showButtonMenu();
                  },
                  backgroundColor: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  minimumSize: const Size(38, 45),
                  builder: (isHovered) => Icon(EvaIcons.funnelOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                ),
              ],
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const TeachingAssignmentFormScreen());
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
                  AppHelper.translate("add_assign"),
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
        return const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()));
      }

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.layersOutline, size: 40, color: Theme.of(context).dividerColor.withOpacity(0.4)),
              const SizedBox(height: 12),
              Text(AppHelper.translate("no_assignments_found"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12)),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 16 : 8, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.items.length,
              padding: EdgeInsets.zero,
              separatorBuilder: (_, __) => const SizedBox(height: 8), // Compact gap
              itemBuilder: (context, index) {
                final assignment = controller.items[index];
                return _buildCompactAssignmentRow(assignment);
              },
            ),
            const SizedBox(height: 14),

            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                  minimumSize: const Size(120, 36),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value) SizedBox(width: 12, height: 12, child: LoadingAnimationWidget()) else Icon(EvaIcons.arrowDownwardOutline, size: 14, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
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

  // --- COMPACT ASSIGNMENT ROW ---
  Widget _buildCompactAssignmentRow(TeachingAssignmentModel assignment) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          ImageWidget(
            imageUrl: null,
            initial: AppHelper.getInitials(assignment.teacherName),
            bgColor: AppHelper.getBgImageColor(assignment.teacherId),
            width: 40, // Compact avatar
            height: 40,
            borderRadius: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assignment.teacherName ?? 'Unknown Teacher',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.08)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(EvaIcons.inboxOutline, size: 10, color: Theme.of(context).primaryColor),
                          const SizedBox(width: 4),
                          Text(
                            assignment.className ?? 'No Class',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.orange.withOpacity(0.08)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(EvaIcons.bookOpenOutline, size: 10, color: Colors.orange.shade700),
                          const SizedBox(width: 4),
                          Text(
                            assignment.subjectName ?? 'No Subject',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.orange.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${assignment.weeklyMeetings ?? 0} Hrs',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.35)),
              ),
              const SizedBox(height: 2),
              PopupMenuButton<String>(
                icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 6,
                offset: const Offset(0, 30),
                onSelected: (value) async {
                  if (value == 'edit') {
                    final result = await AppRoutes.pushGlobalScreen(child: TeachingAssignmentFormScreen(ta: assignment));
                    if (result != null) await controller.refreshData();
                  } else if (value == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                      confirmText: AppHelper.translate('yes').toSentenceCase(),
                      cancelText: AppHelper.translate('cancel').toSentenceCase(),
                      onConfirm: () async {
                        bool success = await controller.deleteData(data: assignment, context: context);
                        if (success) {
                          AppSnackbar.success(context, AppHelper.translate('teaching_assignment_deleted').toSentenceCase());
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
                            Text(AppHelper.translate("edit"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
                              AppHelper.translate("delete_label"),
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.redAccent),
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
}
