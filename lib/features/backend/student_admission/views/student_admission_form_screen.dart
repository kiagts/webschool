import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/Get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/student_admission_form_controller.dart';

class StudentAdmissionFormScreen extends StatefulWidget {
  const StudentAdmissionFormScreen({super.key});

  @override
  State<StudentAdmissionFormScreen> createState() => _StudentAdmissionFormScreenState();
}

class _StudentAdmissionFormScreenState extends State<StudentAdmissionFormScreen> {
  late StudentAdmissionFormController controller;
  Timer? _debounce;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    controller = Get.put(StudentAdmissionFormController());
    super.initState();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    Get.delete<StudentAdmissionFormController>();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (controller.selectedClassroom.value != null) {
        controller.refreshData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('student_admission_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.isLoading.value
            ? const LoadingAnimationWidget()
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
                          if (institutionController.schoolSetting.value?.type == 'university') ...[
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: DropdownSearchFieldWidget<FacultyModel>(
                                labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
                                hintText: AppHelper.translate('select_faculty').toSentenceCase(),
                                selectedValue: controller.selectedFaculty.value,
                                asyncItems: (val) async => await controller.fetchFaculties(),
                                itemAsString: (FacultyModel item) => item.name ?? '',
                                dropdownBuilder: (context, selectedItem) => Text(
                                  controller.selectedFaculty.value?.name ?? AppHelper.translate('select_faculty').toSentenceCase(),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) async {
                                  controller.selectedFaculty.value = item;
                                  controller.resetDownstreamSelections(facultyChanged: true);
                                  controller.departments.assignAll(await controller.fetchDepartments());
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
                                asyncItems: (val) async => await controller.fetchDepartments(),
                                itemAsString: (DepartmentModel item) => item.name ?? '',
                                enable: controller.selectedFaculty.value != null,
                                dropdownBuilder: (context, selectedItem) => Text(
                                  controller.selectedDepartment.value?.name ?? AppHelper.translate('select_department').toSentenceCase(),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                                onChanged: (item) async {
                                  controller.selectedDepartment.value = item;
                                  controller.resetDownstreamSelections(departmentChanged: true);
                                  controller.trackMajors.assignAll(await controller.fetchTrackMajors());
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
                              asyncItems: (val) async => await controller.fetchTrackMajors(),
                              itemAsString: (TrackMajorModel item) => item.name,
                              enable: institutionController.schoolSetting.value?.type == 'university' ? controller.selectedDepartment.value != null : true,
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedTrackMajor.value?.name ?? AppHelper.translate('select_track_major').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) async {
                                controller.selectedTrackMajor.value = item;
                                controller.resetDownstreamSelections(trackMajorChanged: true);
                                controller.sections.assignAll(await controller.fetchSections());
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
                              asyncItems: (val) async => await controller.fetchStudyYears(),
                              itemAsString: (StudyYearModel item) => item.name,
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedStudyYear.value?.name ?? AppHelper.translate('select_study_year').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) async {
                                controller.selectedStudyYear.value = item;
                                controller.resetDownstreamSelections(studyYearChanged: true);
                                controller.sections.assignAll(await controller.fetchSections());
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
                              asyncItems: (val) async => await controller.fetchSections(),
                              itemAsString: (SectionModel item) => item.name ?? '',
                              enable: controller.selectedTrackMajor.value != null && controller.selectedStudyYear.value != null,
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedSection.value?.name ?? AppHelper.translate('select_section').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) async {
                                controller.selectedSection.value = item;
                                controller.resetDownstreamSelections(sectionChanged: true);
                                controller.classrooms.assignAll(await controller.fetchClassrooms());
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DropdownSearchFieldWidget<ClassroomModel>(
                              labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
                              hintText: AppHelper.translate('select_classroom').toSentenceCase(),
                              selectedValue: controller.selectedClassroom.value,
                              asyncItems: (val) async => await controller.fetchClassrooms(),
                              itemAsString: (ClassroomModel item) => item.name ?? '',
                              enable: controller.selectedSection.value != null,
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedClassroom.value?.name ?? AppHelper.translate('select_classroom').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) {
                                controller.selectedClassroom.value = item;
                                controller.availableStudents.clear();
                                controller.selectedStudents.clear();
                                if (item != null) {
                                  controller.refreshData();
                                }
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _studentSelectionFields(context)),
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
                                isLoading: controller.isSaving.value,
                                onTap: controller.selectedStudents.isEmpty
                                    ? null
                                    : () async {
                                        bool? saved = await controller.saveData(context);
                                        if (saved == true && context.mounted) {
                                          AppRoutes.goBack(context: context);
                                        }
                                      },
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

  Widget _studentSelectionFields(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing,
        mainAxisSpacing: kSpacing,
        children: [
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('select_student').toTitleCase(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: controller.searchController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate('search').toSentenceCase(),
                    prefixIcon: Icon(Icons.search, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: 10),
                Container(
                  height: 300,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: controller.selectedClassroom.value == null
                      ? Center(child: Text(AppHelper.translate('select_classroom_first').toSentenceCase(), style: AppDecoration.inputTextStyle(context)))
                      : controller.availableStudents.isEmpty
                      ? Center(child: Text(AppHelper.translate('no_available_students').toSentenceCase(), style: AppDecoration.inputTextStyle(context)))
                      : ListView.builder(
                          controller: controller.scrollController,
                          itemCount: controller.availableStudents.length,
                          itemBuilder: (context, index) {
                            final student = controller.availableStudents[index];
                            return ListTile(
                              title: Text(student.name ?? 'Unnamed Student', style: AppDecoration.inputTextStyle(context)),
                              trailing: IconButton(
                                icon: const Icon(Icons.add, color: Colors.green),
                                onPressed: () {
                                  controller.selectedStudents.add(student);
                                  controller.availableStudents.removeAt(index);
                                  controller.refreshData();
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('selected_students').toTitleCase(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 300,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: controller.selectedStudents.isEmpty
                      ? Center(child: Text(AppHelper.translate('no_students_selected').toSentenceCase(), style: AppDecoration.inputTextStyle(context)))
                      : ListView.builder(
                          itemCount: controller.selectedStudents.length,
                          itemBuilder: (context, index) {
                            final student = controller.selectedStudents[index];
                            return ListTile(
                              title: Text(student.name ?? 'Unnamed Student', style: AppDecoration.inputTextStyle(context)),
                              trailing: IconButton(
                                icon: const Icon(Icons.close, color: Colors.red),
                                onPressed: () {
                                  controller.availableStudents.add(student);
                                  controller.selectedStudents.removeAt(index);
                                  controller.refreshData();
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}
