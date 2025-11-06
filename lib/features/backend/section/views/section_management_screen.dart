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
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../controllers/section_list_controller.dart';
import 'section_form_screen.dart';

class SectionManagementScreen extends StatefulWidget {
  const SectionManagementScreen({super.key});

  @override
  State<SectionManagementScreen> createState() => _SectionManagementScreenState();
}

class _SectionManagementScreenState extends State<SectionManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late SectionListController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(SectionListController(context: context));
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
    Get.delete<SectionListController>();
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
                      AppHelper.translate('no_sections_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(kSpacing),
                      child: _buildSectionList(),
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
                      AppHelper.translate('no_sections_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: _buildSectionList(),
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
            await AppRoutes.pushGlobalScreen(child: SectionFormScreen());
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

  Widget _buildSectionList() {
    return Obx(
      () => Column(
        children: controller.displayItems.asMap().entries.map((entry) {
          final section = entry.value;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: AppHelper.getBgImageColor(section.id ?? ''),
                    borderRadius: BorderRadius.circular(45),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.getInitials(section.name),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.name ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      if (institutionController.schoolSetting.value?.type == 'university') ...[
                        Obx(
                          () {
                            FacultyModel? faculty = controller.faculties.firstWhereOrNull((e) => e.id == section.facultyId);
                            return Text(
                              '${AppHelper.translate('faculty').toSentenceCase()} : ${faculty?.name ?? ''}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w400,
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                              ),
                            );
                          },
                        ),
                        Obx(
                          () {
                            DepartmentModel? department = controller.departments.firstWhereOrNull((e) => e.id == section.departmentId);
                            return Text(
                              '${AppHelper.translate('department').toSentenceCase()} : ${department?.name ?? ''}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w400,
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                              ),
                            );
                          },
                        ),
                      ],
                      Obx(
                        () {
                          TrackMajorModel? trackMajor = controller.trackMajors.firstWhereOrNull((e) => e.id == section.trackMajorId);
                          return Text(
                            '${AppHelper.translate('track_major').toSentenceCase()} : ${trackMajor?.name ?? ''}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w400,
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          );
                        },
                      ),
                      // Obx(
                      //   () {
                      //     StudyYearModel? studyYear = controller.studyYears.firstWhereOrNull((e) => e.id == section.studyYearId);
                      //     return Text(
                      //       '${AppHelper.translate('study_year').toSentenceCase()} : ${studyYear?.name ?? ''}',
                      //       style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      //         fontWeight: FontWeight.w400,
                      //         fontSize: 13,
                      //         color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                      //       ),
                      //     );
                      //   },
                      // ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      await AppRoutes.pushGlobalScreen(child: SectionFormScreen(section: section));
                      await controller.refreshData();
                    } else if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: section, context: context);
                          if (success) {
                            AppSnackbar.success(context, AppHelper.translate('section_deleted').toSentenceCase());
                            await controller.refreshData();
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_section').toSentenceCase());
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
                  icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
