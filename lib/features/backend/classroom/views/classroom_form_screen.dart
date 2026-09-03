import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/Get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:material_ui/material_ui.dart' as mui;

import '../controllers/classroom_form_controller.dart';

class ClassroomFormScreen extends StatefulWidget {
  final ClassroomModel? classroom;
  const ClassroomFormScreen({super.key, this.classroom});

  @override
  State<ClassroomFormScreen> createState() => _ClassroomFormScreenState();
}

class _ClassroomFormScreenState extends State<ClassroomFormScreen> {
  late ClassroomFormController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassroomFormController(classroomData: widget.classroom));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<ClassroomFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('classroom_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Padding(
              padding: EdgeInsets.all(kSpacing),
              child: FormBuilder(
                key: controller.formKey,
                child: StaggeredGrid.count(
                  crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                  crossAxisSpacing: kSpacing,
                  mainAxisSpacing: kSpacing * 2,
                  children: [
                    StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField()),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'name',
                        controller: controller.nameController,
                        decoration: AppDecoration.muiCustomInputDecoration(
                          context,
                          labelText: '${AppHelper.translate('name').toTitleCase()}*',
                          hintText: AppHelper.translate('name').toTitleCase(),
                          prefixIcon: Icon(Remix.user_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'code',
                        controller: controller.codeController,
                        decoration: AppDecoration.muiCustomInputDecoration(
                          context,
                          labelText: '${AppHelper.translate('code').toTitleCase()}*',
                          hintText: AppHelper.translate('code').toTitleCase(),
                          prefixIcon: Icon(Remix.code_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          FormBuilderValidators.maxLength(4, errorText: '${AppHelper.translate('code_max_length')} 4'),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildRunningYearField()),
                    if (institutionController.schoolSetting.value?.type == 'university') ...[
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: DropdownSearchFieldWidget<FacultyModel>(
                          labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
                          hintText: AppHelper.translate('select_faculty').toSentenceCase(),
                          selectedValue: controller.selectedFaculty.value,
                          asyncItems: (filter) async => controller.fetchFaculties(),
                          itemAsString: (FacultyModel item) => item.name ?? '',
                          dropdownBuilder: (context, selectedItem) => Text(
                            controller.selectedFaculty.value?.name ?? AppHelper.translate('select_faculty').toSentenceCase(),
                            style: AppDecoration.inputTextStyle(context),
                          ),
                          onChanged: (item) {
                            controller.selectedFaculty.value = item;
                            controller.selectedDepartment.value = null;
                            controller.selectedTrackMajor.value = null;
                            controller.selectedSection.value = null;
                          },
                          compareFn: (i, s) => i.id == s.id,
                        ),
                      ),
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: DropdownSearchFieldWidget<DepartmentModel>(
                          labelText: '${AppHelper.translate('department').toTitleCase()}*',
                          hintText: AppHelper.translate('select_department').toSentenceCase(),
                          selectedValue: controller.selectedDepartment.value,
                          asyncItems: (filter) async => controller.fetchDepartments(),
                          itemAsString: (DepartmentModel item) => item.name ?? '',
                          enable: controller.selectedFaculty.value != null,
                          dropdownBuilder: (context, selectedItem) => Text(
                            controller.selectedDepartment.value?.name ?? AppHelper.translate('select_department').toSentenceCase(),
                            style: AppDecoration.inputTextStyle(context),
                          ),
                          onChanged: (item) {
                            controller.selectedDepartment.value = item;
                            controller.selectedTrackMajor.value = null;
                            controller.selectedSection.value = null;
                          },
                          compareFn: (i, s) => i.id == s.id,
                        ),
                      ),
                    ],
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: DropdownSearchFieldWidget<TrackMajorModel>(
                        labelText: '${AppHelper.translate('track_major').toTitleCase()}*',
                        hintText: AppHelper.translate('select_track_major').toSentenceCase(),
                        selectedValue: controller.selectedTrackMajor.value,
                        asyncItems: (filter) async => controller.fetchTrackMajors(),
                        itemAsString: (TrackMajorModel item) => item.name,
                        enable: institutionController.schoolSetting.value?.type == 'university' ? controller.selectedDepartment.value != null : true,
                        dropdownBuilder: (context, selectedItem) => Text(
                          controller.selectedTrackMajor.value?.name ?? AppHelper.translate('select_track_major').toSentenceCase(),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                        onChanged: (item) {
                          controller.selectedTrackMajor.value = item;
                          controller.selectedSection.value = null;
                        },
                        compareFn: (i, s) => i.id == s.id,
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: DropdownSearchFieldWidget<StudyYearModel>(
                        labelText: '${AppHelper.translate('study_year').toTitleCase()}*',
                        hintText: AppHelper.translate('select_study_year').toSentenceCase(),
                        selectedValue: controller.selectedStudyYear.value,
                        asyncItems: (filter) async => controller.fetchStudyYears(),
                        itemAsString: (StudyYearModel item) => item.name,
                        dropdownBuilder: (context, selectedItem) => Text(
                          controller.selectedStudyYear.value?.name ?? AppHelper.translate('select_study_year').toSentenceCase(),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                        onChanged: (item) {
                          controller.selectedStudyYear.value = item;
                          controller.selectedSection.value = null;
                        },
                        compareFn: (i, s) => i.id == s.id,
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: DropdownSearchFieldWidget<SectionModel>(
                        labelText: '${AppHelper.translate('section').toTitleCase()}*',
                        hintText: AppHelper.translate('select_section').toSentenceCase(),
                        selectedValue: controller.selectedSection.value,
                        asyncItems: (filter) async => controller.fetchSections(),
                        itemAsString: (SectionModel item) => item.name ?? '',
                        enable: controller.selectedTrackMajor.value != null,
                        dropdownBuilder: (context, selectedItem) => Text(
                          controller.selectedSection.value?.name ?? AppHelper.translate('select_section').toSentenceCase(),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                        onChanged: (item) {
                          controller.selectedSection.value = item;
                        },
                        compareFn: (i, s) => i.id == s.id,
                      ),
                    ),

                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '* ${AppHelper.translate('is_required')}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: DynamicButton(
                          isLoading: controller.isLoading.value,
                          onTap: controller.isLoading.value ? null : () => controller.save(context: context),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.save_line, color: Colors.white),
                              SizedBox(width: 5),
                              Text(
                                AppHelper.translate('save').toTitleCase(),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: Theme.of(context).primaryColor,
                          hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                          padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageField() => Center(
    child: ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.fileImage.value,
      width: 100,
      height: 100,
      borderRadius: 100,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _buildRunningYearField() => Obx(
    () => FormBuilderDropdown<String>(
      name: 'running_year',
      decoration: AppDecoration.muiCustomInputDecoration(
        context,
        labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
        hintText: AppHelper.translate('select_running_year').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      items: controller.runningYears.map((year) {
        return mui.DropdownMenuItem<String>(
          value: year,
          child: Text(year, style: AppDecoration.inputTextStyle(context)),
        );
      }).toList(),
      initialValue: controller.selectedRunningYear.value,
      onChanged: (value) {
        controller.selectedRunningYear.value = value;
      },
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );
}
