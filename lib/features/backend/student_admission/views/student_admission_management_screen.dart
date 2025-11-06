import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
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
import '../controllers/student_admission_list_controller.dart';
import 'student_admission_form_screen.dart';

class StudentAdmissionManagementScreen extends StatefulWidget {
  const StudentAdmissionManagementScreen({super.key});

  @override
  State<StudentAdmissionManagementScreen> createState() => _StudentAdmissionManagementScreenState();
}

class _StudentAdmissionManagementScreenState extends State<StudentAdmissionManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late StudentAdmissionListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(StudentAdmissionListController(context: context));
    _searchTextController.addListener(() {
      if (_searchTextController.text.isEmpty || _searchTextController.text.length >= 3) {
        _onSearchTextChanged(_searchTextController.text);
      }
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
    Get.delete<StudentAdmissionListController>();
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
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 200,
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_students_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(kSpacing),
                      child: _buildStudentList(),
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
                : controller.displayItems.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('no_students_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: Column(
                      children: [
                        _buildStudentList(),
                        _buildPagination(),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget searchWidget() => Row(
    children: [
      // ---- Master checkbox (select all on current page) ----
      Obx(
        () => Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: Checkbox(
            value: controller.selectedAdmissions.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
            side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            onChanged: (bool? value) {
              if (value != null) controller.toggleSelectAll(value);
            },
          ),
        ),
      ),
      Expanded(
        child: SizedBox(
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
                  controller.refreshData(reset: true);
                },
                icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(
              child: const StudentAdmissionFormScreen(),
            );
            if (result != null) await controller.refreshData();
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
          () => DynamicButton(
            isLoading: controller.exporting.value,
            onTap: () => controller.exportToExcel(context),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.file_excel_2_line, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('export_to_excel').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            ),
            backgroundColor: Colors.blueAccent,
            hoverColor: Colors.blueAccent.withOpacity(0.8),
          ),
        ),
        Obx(
          () => controller.selectedAdmissions.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isBulkDeleting.value,
                  onTap: () => _showBulkDeleteDialog(context),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.delete_bin_4_line, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        '${controller.selectedAdmissions.length} ${AppHelper.translate('selected').toTitleCase()}',
                        style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  backgroundColor: Colors.redAccent,
                  hoverColor: Colors.redAccent.withOpacity(0.8),
                )
              : SizedBox.shrink(),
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
              } else if (value == 'running_year') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _RunningYearPickerDialog(
                    selectedRunningYear: controller.selectedRunningYear,
                    runningYears: controller.runningYears,
                    onRunningYearSelected: (year) {
                      controller.selectedRunningYear.value = year;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'status') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _StatusPickerDialog(
                    selectedStatus: controller.selectedAdmissionStatus,
                    onStatusSelected: (status) {
                      controller.selectedAdmissionStatus.value = status;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'reset') {
                if (controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null || controller.selectedAdmissionStatus.value != null) {
                  controller.selectedClassroom.value = null;
                  controller.selectedRunningYear.value = null;
                  controller.selectedAdmissionStatus.value = null;
                  controller.refreshData(reset: true);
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
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedClassroom.value != null ? Theme.of(context).colorScheme.primary : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'running_year',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.calendar_line, size: 20, color: controller.selectedRunningYear.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_running_year').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedRunningYear.value != null ? Theme.of(context).colorScheme.primary : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'status',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.user_settings_line, size: 20, color: controller.selectedAdmissionStatus.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_status').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedAdmissionStatus.value != null ? Theme.of(context).colorScheme.primary : null,
                        ),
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
              showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null || controller.selectedAdmissionStatus.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.primary),
              child: Icon(EvaIcons.funnelOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentList() {
    return Obx(
      () => Column(
        children: controller.displayItems.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final student = controller.students.firstWhereOrNull((s) => s.id == item.userId);
          final classroom = controller.classrooms.firstWhereOrNull((c) => c.id == item.classroomId);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Checkbox(
                  value: controller.selectedAdmissions.contains(item.id),
                  side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                  onChanged: (bool? v) {
                    if (v != null) controller.toggleAdmissionSelection(item.id!);
                  },
                ),
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: AppHelper.getBgImageColor(item.id ?? ''),
                    borderRadius: BorderRadius.circular(45),
                  ),
                  child: Center(
                    child: ImageWidget(
                      imageUrl: student?.image ?? '',
                      width: 45,
                      height: 45,
                      borderRadius: 45,
                      initial: AppHelper.getInitials(student?.name),
                      bgColor: AppHelper.getBgImageColor(student?.id),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student?.name ?? AppHelper.translate('unknown_student'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${classroom?.name ?? AppHelper.translate('unknown')} - ${AppHelper.translate(item.admissionStatus ?? '').toSentenceCase()}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                      Text(
                        '${AppHelper.translate('running_year')}: ${item.runningYear ?? AppHelper.translate('unknown')}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: item, context: context);
                          if (success) {
                            AppSnackbar.success(context, AppHelper.translate('student_deleted').toSentenceCase());
                            await controller.refreshData();
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_student').toSentenceCase());
                          }
                        },
                      );
                    } else if (value == 'terminate') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('terminate_confirmation').toSentenceCase(),
                        content: AppHelper.translate('terminate_student_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          await controller.terminateStudent(item.id!, context);
                        },
                      );
                    } else if (value == 'activate') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('activate_confirmation').toSentenceCase(),
                        content: AppHelper.translate('activate_student_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          await controller.activateStudent(item.id!, context);
                        },
                      );
                    }
                  },
                  itemBuilder: (context) => [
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
                    if (item.admissionStatus == 'active')
                      PopupMenuItem(
                        value: 'terminate',
                        child: Row(
                          children: [
                            const Icon(Remix.forbid_line, size: 20, color: Colors.orange),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('terminate').toSentenceCase()),
                          ],
                        ),
                      ),
                    if (item.admissionStatus != 'active')
                      PopupMenuItem(
                        value: 'activate',
                        child: Row(
                          children: [
                            const Icon(Remix.checkbox_circle_line, size: 20, color: Colors.green),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('activate').toSentenceCase()),
                          ],
                        ),
                      ),
                  ],
                  icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                ),
              ],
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
              AppHelper.translate(
                'showing_entries',
                args: [
                  ((controller.currentPage.value - 1) * controller.pageSize + 1).toString(),
                  (controller.currentPage.value * controller.pageSize).clamp(0, controller.totalStudentsInClassroom.value).toString(),
                  controller.totalStudentsInClassroom.value.toString(),
                ],
              ).toSentenceCase(),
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

  void _showBulkDeleteDialog(BuildContext ctx) {
    AppDialog.show(
      context: ctx,
      title: AppHelper.translate('delete_selected').toTitleCase(),
      content: AppHelper.translate('delete_selected_confirmation', args: [controller.selectedAdmissions.length.toString()]).toSentenceCase(),
      confirmText: AppHelper.translate('delete').toTitleCase(),
      cancelText: AppHelper.translate('cancel').toTitleCase(),
      onConfirm: () async {
        await controller.bulkDeleteSelected(ctx);
      },
    );
  }
}

class _RunningYearPickerDialog extends StatelessWidget {
  final Rxn<String> selectedRunningYear;
  final List<String> runningYears;
  final Function(String?) onRunningYearSelected;

  const _RunningYearPickerDialog({
    required this.selectedRunningYear,
    required this.runningYears,
    required this.onRunningYearSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 600),
      margin: EdgeInsets.all(kSpacing),
      padding: EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_running_year').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: runningYears.length + 1,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final isSelected = selectedRunningYear.value == null;
                  return ListTile(
                    title: Text(
                      AppHelper.translate('all').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Theme.of(context).colorScheme.primary : null,
                      ),
                    ),
                    trailing: Radio<String?>(
                      value: null,
                      groupValue: selectedRunningYear.value,
                      onChanged: (value) {
                        onRunningYearSelected(value);
                        Navigator.pop(context);
                      },
                    ),
                  );
                }
                final year = runningYears[index - 1];
                final isSelected = selectedRunningYear.value == year;
                return ListTile(
                  title: Text(
                    year,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  trailing: Radio<String?>(
                    value: year,
                    groupValue: selectedRunningYear.value,
                    onChanged: (value) {
                      onRunningYearSelected(value);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppHelper.translate('done').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPickerDialog extends StatelessWidget {
  final Rxn<String> selectedStatus;
  final Function(String?) onStatusSelected;

  const _StatusPickerDialog({
    required this.selectedStatus,
    required this.onStatusSelected,
  });

  @override
  Widget build(BuildContext context) {
    final statuses = [null, 'active', 'terminated', 'graduated'];
    return Container(
      constraints: BoxConstraints(maxWidth: 600),
      margin: EdgeInsets.all(kSpacing),
      padding: EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_status').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: statuses.length,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              itemBuilder: (context, index) {
                final status = statuses[index];
                final isSelected = selectedStatus.value == status;
                return ListTile(
                  title: Text(
                    status == null ? AppHelper.translate('all').toSentenceCase() : AppHelper.translate(status).toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  trailing: Radio<String?>(
                    value: status,
                    groupValue: selectedStatus.value,
                    onChanged: (value) {
                      onStatusSelected(value);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppHelper.translate('done').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
