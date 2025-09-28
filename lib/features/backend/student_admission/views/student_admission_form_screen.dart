import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/student_admission_form_controller.dart';

class StudentAdmissionFormScreen extends StatefulWidget {
  const StudentAdmissionFormScreen({super.key});

  @override
  State<StudentAdmissionFormScreen> createState() => _StudentAdmissionFormScreenState();
}

class _StudentAdmissionFormScreenState extends State<StudentAdmissionFormScreen> {
  late StudentAdmissionFormController controller;
  Timer? _debounce;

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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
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
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _classroomField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _studentSelectionFields(context)),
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

  Widget _classroomField() => Obx(
    () => FormBuilderDropdown<ClassroomModel>(
      name: 'classroom',
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('select_classroom').toTitleCase()}*',
        hintText: AppHelper.translate('select_classroom').toSentenceCase(),
        prefixIcon: Icon(Remix.building_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      items: controller.classrooms.isEmpty
          ? [
              DropdownMenuItem<ClassroomModel>(
                value: null,
                enabled: false,
                child: Text(AppHelper.translate('no_classrooms_available'), style: AppDecoration.inputTextStyle(context)),
              ),
            ]
          : controller.classrooms.map((classroom) {
              return DropdownMenuItem<ClassroomModel>(
                value: classroom,
                child: Text(classroom.name ?? 'Unnamed Classroom', style: AppDecoration.inputTextStyle(context)),
              );
            }).toList(),
      initialValue: controller.selectedClassroom.value,
      onChanged: (value) {
        controller.selectedClassroom.value = value;
        controller.refreshData();
      },
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );

  Widget _studentSelectionFields(BuildContext context) => Obx(
    () => Column(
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
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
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
                        ? Center(child: Text(AppHelper.translate('select_classroom_first'), style: AppDecoration.inputTextStyle(context)))
                        : controller.availableStudents.isEmpty
                        ? Center(child: Text(AppHelper.translate('no_available_students'), style: AppDecoration.inputTextStyle(context)))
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
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 300,
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                      borderRadius: BorderRadius.circular(kBorderRadius),
                    ),
                    child: controller.selectedStudents.isEmpty
                        ? Center(child: Text(AppHelper.translate('no_students_selected'), style: AppDecoration.inputTextStyle(context)))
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
    ),
  );
}
