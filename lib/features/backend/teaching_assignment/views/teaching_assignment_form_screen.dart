import 'package:dropdown_search/dropdown_search.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/teaching_assignment_form_controller.dart';

class TeachingAssignmentFormScreen extends StatefulWidget {
  final TeachingAssignmentModel? ta;
  const TeachingAssignmentFormScreen({super.key, this.ta});

  @override
  State<TeachingAssignmentFormScreen> createState() => _TeachingAssignmentFormScreenState();
}

class _TeachingAssignmentFormScreenState extends State<TeachingAssignmentFormScreen> {
  late TeachingAssignmentFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TeachingAssignmentFormController(ta: widget.ta));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<TeachingAssignmentFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('teaching_assignment_form').toTitleCase(),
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
              child: StaggeredGrid.count(
                crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                crossAxisSpacing: kSpacing,
                mainAxisSpacing: kSpacing * 2,
                children: [
                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _classroomField()),
                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _subjectTeacher()),
                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _subjectField()),
                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _weeklyMeetingsField()),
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
    );
  }

  Widget _classroomField() {
    // If Editing (ta != null), use the existing Single Select Widget
    if (widget.ta != null) {
      return Obx(
        () => DropdownSearchFieldWidget<ClassroomModel>(
          labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
          hintText: AppHelper.translate('select_classroom').toSentenceCase(),
          selectedValue: controller.selectedClassroom.value,
          // SORTED HERE
          asyncItems: (filter) async {
            var items = await AcademyService.getClassroom();
            items.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
            return items;
          },
          itemAsString: (ClassroomModel item) => item.name ?? '',
          dropdownBuilder: (context, selectedItem) => Text(
            controller.selectedClassroom.value?.name ?? AppHelper.translate('select_classroom').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) => controller.selectedClassroom.value = item,
          compareFn: (i, s) => i.id == s.id,
        ),
      );
    }

    // If Adding (ta == null), use Multi Select
    return Obx(
      () {
        return DropdownSearch<ClassroomModel>.multiSelection(
          // SORTED HERE
          items: (filter, loadProps) async {
            var items = await AcademyService.getClassroom();
            items.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
            return items;
          },
          itemAsString: (ClassroomModel item) => item.name ?? '',
          compareFn: (i, s) => i.id == s.id,
          selectedItems: controller.selectedClassrooms.toList(),

          dropdownBuilder: (context, selectedItems) {
            if (selectedItems.isEmpty) {
              return Text(
                AppHelper.translate('select_classroom_multiple').toSentenceCase(),
                style: AppDecoration.inputTextStyle(context),
              );
            }
            return Text(
              selectedItems.map((e) => e.name).join(', '),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },

          decoratorProps: DropDownDecoratorProps(
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
              hintText: AppHelper.translate('select_classroom_multiple').toSentenceCase(),
            ),
          ),
          popupProps: MultiSelectionPopupProps.menu(
            showSearchBox: true,

            searchFieldProps: TextFieldProps(
              decoration: AppDecoration.customInputDecoration(context).copyWith(
                hintText: AppHelper.translate('search'),
                prefixIcon: Icon(Remix.search_line),
              ),
            ),
            onItemAdded: (selectedItems, addedItem) {
              controller.selectedClassrooms.assignAll(selectedItems);
            },
            validationBuilder: (ctx, selectedItems) {
              return Container(
                color: Theme.of(context).primaryColor.withOpacity(0.1),
                height: 50,
                alignment: Alignment.center,
                child: Text(
                  "${selectedItems.length} ${AppHelper.translate('selected')}",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _subjectTeacher() => Obx(
    () => DropdownSearchFieldWidget<UserModel>(
      labelText: '${AppHelper.translate('teacher').toTitleCase()}*',
      hintText: AppHelper.translate('select_teacher').toSentenceCase(),
      selectedValue: controller.selectedTeacher.value,
      // SORTED HERE
      asyncItems: (filter) async {
        var items = await UserService.getUserByType('teacher');
        items.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        return items;
      },
      itemAsString: (UserModel item) => item.name ?? '',
      dropdownBuilder: (context, selectedItem) => Text(
        controller.selectedTeacher.value?.name ?? AppHelper.translate('select_teacher').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (item) => controller.selectedTeacher.value = item,
      compareFn: (i, s) => i.id == s.id,
    ),
  );

  Widget _subjectField() => Obx(
    () => DropdownSearchFieldWidget<SubjectModel>(
      labelText: '${AppHelper.translate('subject').toTitleCase()}*',
      hintText: AppHelper.translate('select_subject').toSentenceCase(),
      selectedValue: controller.selectedSubject.value,
      // SORTED HERE
      asyncItems: (filter) async {
        var items = await AcademyService.getSubject('');
        items.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        return items;
      },
      itemAsString: (SubjectModel item) => item.name ?? '',
      dropdownBuilder: (context, selectedItem) => Text(
        controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (item) => controller.selectedSubject.value = item,
      compareFn: (i, s) => i.id == s.id,
    ),
  );

  Widget _weeklyMeetingsField() {
    return FormBuilderTextField(
      name: 'weekly_meetings',
      controller: controller.weeklyMeetingTX,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('weekly_meetings').toTitleCase()}*',
        hintText: AppHelper.translate('enter_weekly_meetings').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      style: AppDecoration.inputTextStyle(context),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    );
  }
}
