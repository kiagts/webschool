import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/classroom_form_controller.dart';

class ClassroomFormScreen extends StatefulWidget {
  final ClassroomModel? classroom;
  const ClassroomFormScreen({super.key, this.classroom});

  @override
  State<ClassroomFormScreen> createState() => _ClassroomFormScreenState();
}

class _ClassroomFormScreenState extends State<ClassroomFormScreen> {
  late ClassroomFormController controller;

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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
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
                        decoration: AppDecoration.customInputDecoration(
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
                        decoration: AppDecoration.customInputDecoration(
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
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildDepartmentField()),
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
                          onTap: () => controller.save(context: context),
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
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
        hintText: AppHelper.translate('select_running_year').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      items: controller.runningYears.map((year) {
        return DropdownMenuItem<String>(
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

  Widget _buildDepartmentField() => Obx(
    () => DropdownSearchFieldWidget<DepartmentModel>(
      labelText: '${AppHelper.translate('department').toTitleCase()}*',
      hintText: AppHelper.translate('select_department').toSentenceCase(),
      selectedValue: controller.selectedDepartment.value,
      asyncItems: (filter) async => controller.fetchDepartments(),
      itemAsString: (DepartmentModel item) => item.name ?? '',
      dropdownBuilder: (context, selectedItem) => Text(
        controller.selectedDepartment.value?.name ?? AppHelper.translate('select_department').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (item) {
        controller.selectedDepartment.value = item;
      },
      compareFn: (i, s) => i.id == s.id,
    ),
  );
}
