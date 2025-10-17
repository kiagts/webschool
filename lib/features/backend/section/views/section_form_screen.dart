import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:easy_localization/easy_localization.dart';
import '../controllers/section_form_controller.dart';

class SectionFormScreen extends StatefulWidget {
  final SectionModel? section;
  const SectionFormScreen({super.key, this.section});

  @override
  State<SectionFormScreen> createState() => _SectionFormScreenState();
}

class _SectionFormScreenState extends State<SectionFormScreen> {
  late SectionFormController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SectionFormController(sectionData: widget.section));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<SectionFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('section_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.firstLoading.value
            ? LoadingAnimationWidget()
            : SingleChildScrollView(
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
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: FormBuilderTextField(
                              name: 'name',
                              controller: controller.nameController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                hintText: AppHelper.translate('section_name').toTitleCase(),
                                prefixIcon: Icon(
                                  Remix.book_line,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                ),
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
                              name: 'study_duration',
                              controller: controller.studyDurationController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                hintText: AppHelper.translate('study_duration_years').toSentenceCase(),
                                prefixIcon: Icon(
                                  Remix.calendar_line,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                ),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              keyboardType: TextInputType.number,
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.integer(errorText: AppHelper.translate('invalid_number')),
                              ]),
                            ),
                          ),

                          if (institutionController.schoolSetting.value?.type == 'university') ...[
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: DropdownSearchFieldWidget<FacultyModel>(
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
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: DropdownSearchFieldWidget<DepartmentModel>(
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
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: DropdownSearchFieldWidget<TrackMajorModel>(
                                hintText: AppHelper.translate('select_track_major').toSentenceCase(),
                                selectedValue: controller.selectedTrackMajor.value,
                                asyncItems: (filter) async => controller.fetchTrackMajors(),
                                itemAsString: (TrackMajorModel item) => item.name,
                                enable: controller.selectedDepartment.value != null,
                                dropdownBuilder: (context, selectedItem) => Text(
                                  controller.selectedTrackMajor.value?.name ?? AppHelper.translate('select_track_major').toSentenceCase(),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) {
                                  controller.selectedTrackMajor.value = item;
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ] else ...[
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: DropdownSearchFieldWidget<TrackMajorModel>(
                                hintText: AppHelper.translate('select_track_major').toSentenceCase(),
                                selectedValue: controller.selectedTrackMajor.value,
                                asyncItems: (filter) async => controller.fetchTrackMajors(),
                                itemAsString: (TrackMajorModel item) => item.name,
                                dropdownBuilder: (context, selectedItem) => Text(
                                  controller.selectedTrackMajor.value?.name ?? AppHelper.translate('select_track_major').toSentenceCase(),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) {
                                  controller.selectedTrackMajor.value = item;
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ],
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DropdownSearchFieldWidget<StudyYearModel>(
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
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
                                    Icon(
                                      Remix.save_line,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      AppHelper.translate('save').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
}
