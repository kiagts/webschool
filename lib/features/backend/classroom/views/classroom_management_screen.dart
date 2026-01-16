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
    _searchTextController.addListener(() {
      _onSearchTextChanged(_searchTextController.text);
    });
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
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
                      AppHelper.translate('no_classrooms_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(kSpacing),
                      child: _buildClassroomList(),
                    ),
                    SafeArea(top: false, child: SizedBox.shrink()),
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
                      AppHelper.translate('no_classrooms_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: _buildClassroomList(),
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
      onChanged: _onSearchTextChanged,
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
            controller.searchText.text = '';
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
            await AppRoutes.pushGlobalScreen(child: ClassroomFormScreen());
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
      ],
    );
  }

  Widget _buildClassroomList() {
    return Obx(
      () => Column(
        children: controller.displayItems.asMap().entries.map((entry) {
          final classroom = entry.value;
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
                tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                visualDensity: VisualDensity(horizontal: -2),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                leading: ImageWidget(
                  imageUrl: classroom.image,
                  height: 45,
                  width: 45,
                  borderRadius: 45,
                  initial: AppHelper.getInitials(classroom.name),
                  bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
                ),
                title: Text(
                  classroom.name ?? '',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${AppHelper.translate('code').toSentenceCase()} : ${classroom.code ?? ''}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                trailing: PopupMenuButton<String>(
                  style: ButtonStyle(visualDensity: VisualDensity(horizontal: -2, vertical: -2)),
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
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_classroom').toSentenceCase());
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
                  icon: Icon(
                    EvaIcons.moreVertical,
                    size: 22,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
                children: [
                  SizedBox(width: double.infinity), // Force full width
                  if (institutionController.schoolSetting.value?.type == 'university') ...[
                    Obx(
                      () {
                        FacultyModel? faculty = controller.faculties.firstWhereOrNull((e) => e.id == classroom.facultyId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${AppHelper.translate('faculty').toSentenceCase()} : ${faculty?.name ?? ''}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w400,
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                        );
                      },
                    ),
                    Obx(
                      () {
                        DepartmentModel? department = controller.departments.firstWhereOrNull((e) => e.id == classroom.departmentId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${AppHelper.translate('department').toSentenceCase()} : ${department?.name ?? ''}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w400,
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  Obx(
                    () {
                      TrackMajorModel? trackMajor = controller.trackMajors.firstWhereOrNull((e) => e.id == classroom.trackMajorId);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${AppHelper.translate('track_major').toSentenceCase()} : ${trackMajor?.name ?? ''}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                          ),
                        ),
                      );
                    },
                  ),
                  Obx(
                    () {
                      SectionModel? section = controller.sections.firstWhereOrNull((e) => e.id == classroom.sectionId);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${AppHelper.translate('section').toSentenceCase()} : ${section?.name ?? ''}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                          ),
                        ),
                      );
                    },
                  ),
                  Obx(
                    () {
                      StudyYearModel? studyYear = controller.studyYears.firstWhereOrNull((e) => e.id == classroom.studyYearId);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${AppHelper.translate('study_year').toSentenceCase()} : ${studyYear?.name ?? ''}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                          ),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${AppHelper.translate('running_year').toSentenceCase()} : ${classroom.runningYear ?? '-'}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w400,
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
