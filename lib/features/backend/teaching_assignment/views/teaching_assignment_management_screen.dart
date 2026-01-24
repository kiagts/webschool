import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_form_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(TeachingAssignmentListController(context: context));
    _searchTextController.addListener(() {
      _onSearchTextChanged(_searchTextController.text);
    });
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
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
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 180, child: searchWidget()),
              topMenu(isMobile: true),
            ],
          ),
        ),
        Obx(
          () => controller.firstLoading.value
              ? SizedBox(height: 200, child: LoadingAnimationWidget())
              : controller.displayGroups.isEmpty
              ? SizedBox(
                  height: 200,
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_teaching_assignments_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(kSpacing),
                      child: _buildAssignmentList(),
                    ),
                    SafeArea(top: false, child: _buildPagination()),
                  ],
                ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        Expanded(
          child: Obx(
            () => controller.firstLoading.value
                ? LoadingAnimationWidget()
                : controller.displayGroups.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('no_teaching_assignments_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: Column(
                      children: [
                        _buildAssignmentList(),
                        _buildPagination(),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            controller.searchQuery.value = '';
            controller.refreshData();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: TeachingAssignmentFormScreen());
            controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EvaIcons.plus, color: Colors.white),
              if (!isMobile) ...[
                SizedBox(width: 4),
                Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
              ],
            ],
          ),
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
        ),
        Obx(
          () => PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'classroom') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => ClassroomPickerDialog(
                    selectedClassroom: controller.selectedClassroom,
                    onClassroomSelected: (classroom) {
                      controller.selectedClassroom.value = classroom;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'subject') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => SubjectPickerDialog(
                    selectedSubject: controller.selectedSubject,
                    onSubjectSelected: (subject) {
                      controller.selectedSubject.value = subject;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'teacher') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => TeacherPickerDialog(
                    selectedTeacher: controller.selectedTeacher,
                    onTeacherSelected: (teacher) {
                      controller.selectedTeacher.value = teacher;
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
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.building_2_line, size: 20, color: controller.selectedClassroom.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_classroom').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedClassroom.value != null ? Theme.of(context).colorScheme.primary : null),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'subject',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.book_open_line, size: 20, color: controller.selectedSubject.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_subject').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedSubject.value != null ? Theme.of(context).colorScheme.primary : null),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'teacher',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.user_3_line, size: 20, color: controller.selectedTeacher.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_teacher').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedTeacher.value != null ? Theme.of(context).colorScheme.primary : null),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(Remix.refresh_line, size: 20),
                    const SizedBox(width: 8),
                    Text(AppHelper.translate('reset').toSentenceCase()),
                  ],
                ),
              ),
            ],
            icon: badges.Badge(
              showBadge: controller.selectedTeacher.value != null || controller.selectedSubject.value != null || controller.selectedClassroom.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.primary),
              child: Icon(EvaIcons.funnelOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssignmentList() {
    return Obx(
      () => Column(
        children: controller.displayGroups.map((group) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: false,
                tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                leading: ImageWidget(
                  imageUrl: group.teacher?.image,
                  initial: AppHelper.getInitials(group.teacherName),
                  bgColor: AppHelper.getBgImageColor(group.teacher?.id ?? ''),
                  width: 40,
                  height: 40,
                  borderRadius: 40,
                ),

                title: Text(
                  group.teacherName,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 2.0),
                  child: Row(
                    children: [
                      Text(
                        '${group.assignments.length} ${AppHelper.translate('classes').toSentenceCase()}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w400,
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        child: Text(
                          '•',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
                        ),
                      ),
                      Text(
                        '${group.totalWeeklyHours} ${AppHelper.translate('weekly_hours').toSentenceCase()}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w400,
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                children: group.assignments.map((assignment) {
                  final classroom = controller.classrooms.firstWhereOrNull((c) => c.id == assignment.classroomId);
                  final subject = controller.subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);

                  return Container(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1))),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Remix.book_read_line, size: 20, color: Theme.of(context).colorScheme.primary.withOpacity(0.7)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${classroom?.name ?? AppHelper.translate('unknown')} - ${subject?.name ?? AppHelper.translate('unknown')}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 14),
                              ),
                              Text(
                                '${AppHelper.translate('weekly_meetings')}: ${assignment.weeklyMeetings ?? 0}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w400,
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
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
                                    // No need to call refreshData here as deleteData updates local state
                                  } else {
                                    AppSnackbar.error(context, AppHelper.translate('error_deleting_teaching_assignment').toSentenceCase());
                                  }
                                },
                              );
                            }
                          },
                          itemBuilder: (context) {
                            final currentUser = Get.find<UserController>().userData.value;
                            List<PopupMenuItem<String>> items = [];
                            if (currentUser?.role == 'admin') {
                              items.addAll([
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      const Icon(Remix.pencil_line, size: 20, color: Colors.orange),
                                      const SizedBox(width: 8),
                                      Text(AppHelper.translate('edit').toSentenceCase()),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      const Icon(Remix.delete_bin_4_line, size: 20, color: Colors.red),
                                      const SizedBox(width: 8),
                                      Text(AppHelper.translate('delete').toSentenceCase()),
                                    ],
                                  ),
                                ),
                              ]);
                            }
                            return items;
                          },
                          icon: Icon(EvaIcons.moreVertical, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPagination() {
    return Obx(
      () => Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              // Updated to show "Teachers" count logic or "Entries" based on total assignments?
              // Usually grouping hides standard "entry" count, but we can show "Showing X-Y of Z Teachers"
              'Showing ${(controller.currentPage.value - 1) * controller.pageSize + 1} - ${((controller.currentPage.value - 1) * controller.pageSize) + controller.displayGroups.length} of ${controller.totalGroups.value} Teachers',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
            Row(
              children: [
                DynamicButton(
                  onTap: controller.currentPage.value > 1 ? () => controller.previousPage() : null,
                  builder: (isHovered) => Icon(
                    Remix.arrow_left_s_line,
                    color: Colors.white,
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ),
                const SizedBox(width: 8),
                Text(
                  '${controller.currentPage.value}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                const SizedBox(width: 8),
                DynamicButton(
                  onTap: controller.hasMorePages.value ? () => controller.nextPage() : null,
                  builder: (isHovered) => Icon(
                    Remix.arrow_right_s_line,
                    color: Colors.white,
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
