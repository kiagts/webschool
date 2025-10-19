import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:easy_localization/easy_localization.dart';
import '../components/admin_picker_dialog.dart';
import '../controllers/department_form_controller.dart';

class DepartmentFormScreen extends StatefulWidget {
  final DepartmentModel? department;
  const DepartmentFormScreen({super.key, this.department});

  @override
  State<DepartmentFormScreen> createState() => _DepartmentFormScreenState();
}

class _DepartmentFormScreenState extends State<DepartmentFormScreen> {
  late DepartmentFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(DepartmentFormController(departmentData: widget.department));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<DepartmentFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('department_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          child: Container(
            padding: EdgeInsets.all(kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormBuilder(
                  key: controller.formKey,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FormBuilderTextField(
                              name: 'name',
                              controller: controller.nameController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                //labelText: '${AppHelper.translate('department_name').toTitleCase()}*',
                                hintText: AppHelper.translate('department_name').toTitleCase(),
                                prefixIcon: Icon(
                                  Remix.building_2_line,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                ),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              ]),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: kSpacing),
                            child: DynamicButton(
                              onTap: () {
                                AppModal.show(
                                  context: context,
                                  builder: (ctx) => AdminPickerDialog(
                                    selectedAdmins: controller.selectedAdmins,
                                    onAdminsSelected: (selected) {
                                      controller.selectedAdmins.assignAll(selected);
                                    },
                                  ),
                                );
                              },
                              minimumSize: Size(55, 55),
                              builder: (isHovered) => Row(
                                children: [
                                  Icon(EvaIcons.personAddOutline, color: Colors.white),
                                  if (ResponsiveBuilder.isDesktop(context))
                                    Padding(
                                      padding: const EdgeInsets.only(left: kSpacing / 2),
                                      child: Text(
                                        AppHelper.translate('add_admin').toSentenceCase(),
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                                      ),
                                    ),
                                ],
                              ),
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: kSpacing),
                      DropdownSearchFieldWidget<FacultyModel>(
                        //labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
                        hintText: AppHelper.translate('select_faculty').toSentenceCase(),
                        selectedValue: controller.selectedFaculty.value,
                        asyncItems: (filter) async {
                          final faculties = await controller.fetchFaculties();
                          return [FacultyModel(id: null, name: AppHelper.translate('none'))] + faculties;
                        },
                        itemAsString: (FacultyModel item) => item.name ?? '',
                        dropdownBuilder: (context, selectedItem) => Text(
                          controller.selectedFaculty.value?.name ?? AppHelper.translate('select_faculty').toSentenceCase(),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                        onChanged: (item) {
                          print('item ${item?.id}');
                          controller.selectedFaculty.value = item;
                        },
                        compareFn: (i, s) => i.id == s.id,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: kSpacing * 2),
                Wrap(
                  spacing: kSpacing,
                  runSpacing: kSpacing,
                  children: controller.selectedAdmins.map((admin) {
                    return Chip(
                      label: Text(admin.name ?? ''),
                      onDeleted: () => controller.selectedAdmins.remove(admin),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      deleteIcon: Icon(Remix.close_circle_line, size: 18, color: Colors.red),
                    );
                  }).toList(),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: DynamicButton(
                      isLoading: controller.isLoading.value,
                      onTap: controller.isLoading.value ? null : () => controller.save(context: context),
                      builder: (isHovered) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            EvaIcons.paperPlaneOutline,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            AppHelper.translate('save').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: Theme.of(context).primaryColor,
                      hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                      minimumSize: Size(50, 50),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
