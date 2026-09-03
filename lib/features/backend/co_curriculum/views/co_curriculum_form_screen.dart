import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:material_ui/material_ui.dart' as mui;

import '../controllers/co_curriculum_form_controller.dart';

class CoCurriculumFormScreen extends StatefulWidget {
  final CoCurriculumModel? data;
  const CoCurriculumFormScreen({super.key, this.data});

  @override
  State<CoCurriculumFormScreen> createState() => _CoCurriculumFormScreenState();
}

class _CoCurriculumFormScreenState extends State<CoCurriculumFormScreen> {
  late CoCurriculumFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(CoCurriculumFormController(coCurriculumData: widget.data));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<CoCurriculumFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('co_curriculum_form').toTitleCase(),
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
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'name',
                        controller: controller.nameController,
                        decoration: AppDecoration.muiCustomInputDecoration(
                          context,
                          labelText: '${AppHelper.translate('name').toTitleCase()}*',
                          hintText: AppHelper.translate('name').toTitleCase(),
                          prefixIcon: Icon(Remix.award_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        ]),
                      ),
                    ),
                    StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildCategoryField()),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'schedule',
                        controller: controller.scheduleController,
                        decoration: AppDecoration.muiCustomInputDecoration(
                          context,
                          labelText: AppHelper.translate('schedule').toTitleCase(),
                          hintText: AppHelper.translate('schedule_hint').toTitleCase(),
                          prefixIcon: Icon(Remix.calendar_event_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FormBuilderTextField(
                        name: 'location',
                        controller: controller.locationController,
                        decoration: AppDecoration.muiCustomInputDecoration(
                          context,
                          labelText: AppHelper.translate('location').toTitleCase(),
                          hintText: AppHelper.translate('location_hint').toTitleCase(),
                          prefixIcon: Icon(Remix.map_pin_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        style: AppDecoration.inputTextStyle(context),
                      ),
                    ),
                    StaggeredGridTile.fit(
                      crossAxisCellCount: 2,
                      child: FormBuilderSwitch(
                        name: 'is_active',
                        title: Text(
                          AppHelper.translate('active_status').toTitleCase(),
                          style: AppDecoration.inputTextStyle(context),
                        ),
                        subtitle: Text(
                          AppHelper.translate('active_status_description').toSentenceCase(),
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                        initialValue: controller.isActive.value,
                        onChanged: (value) => controller.isActive.value = value ?? true,
                        activeColor: Theme.of(context).primaryColor,
                        decoration: mui.InputDecoration(
                          border: mui.InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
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
                          onTap: () => controller.save(context: context),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Remix.save_line, color: Colors.white),
                              const SizedBox(width: 5),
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
                          padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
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

  Widget _buildCategoryField() => Obx(
    () {
      return FormBuilderDropdown<String>(
        name: 'category',
        decoration: AppDecoration.muiCustomInputDecoration(
          context,
          labelText: '${AppHelper.translate('category').toTitleCase()}*',
          hintText: AppHelper.translate('select_category').toSentenceCase(),
          prefixIcon: Icon(Remix.filter_3_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
        ),
        items: controller.categoryOptions.map((category) {
          return mui.DropdownMenuItem<String>(
            value: category,
            child: Text(category, style: AppDecoration.inputTextStyle(context)),
          );
        }).toList(),
        initialValue: controller.selectedCategory.value,
        onChanged: (value) {
          controller.selectedCategory.value = value;
        },
        validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
      );
    },
  );
}
