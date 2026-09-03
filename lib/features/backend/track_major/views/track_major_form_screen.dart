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
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/track_major_form_controller.dart';

import 'package:material_ui/material_ui.dart' as mui;

class TrackMajorFormScreen extends StatefulWidget {
  final TrackMajorModel? trackMajor;
  const TrackMajorFormScreen({super.key, this.trackMajor});

  @override
  State<TrackMajorFormScreen> createState() => _TrackMajorFormScreenState();
}

class _TrackMajorFormScreenState extends State<TrackMajorFormScreen> {
  late TrackMajorFormController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(TrackMajorFormController(trackMajorData: widget.trackMajor));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<TrackMajorFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('track_major_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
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
                              decoration: AppDecoration.muiCustomInputDecoration(
                                context,
                                hintText: AppHelper.translate('track_major_name').toTitleCase(),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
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
                                  controller.selectedDepartment.value = null; // Reset department when faculty changes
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
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ],

                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: FormBuilderDropdown<String>(
                              name: 'learning_mode',
                              hint: Text(
                                AppHelper.translate('select_learning_mode').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              decoration: AppDecoration.muiCustomInputDecoration(
                                context,
                                //hintText: AppHelper.translate('select_learning_mode').toSentenceCase(),
                              ),
                              items: ['inPerson', 'remote'].map((mode) {
                                return mui.DropdownMenuItem<String>(
                                  value: mode,
                                  child: Text(AppHelper.translate(mode).toSentenceCase(), style: AppDecoration.inputTextStyle(context)),
                                );
                              }).toList(),
                              initialValue: controller.selectedLearningMode.value,

                              onChanged: (value) {
                                controller.selectedLearningMode.value = value;
                              },
                              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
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
                                    Icon(
                                      Remix.save_line,
                                      color: Colors.white,
                                    ),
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
}
