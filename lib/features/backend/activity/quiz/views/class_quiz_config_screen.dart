import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/class_quiz_config_controller.dart';

class ClassQuizConfigScreen extends StatefulWidget {
  final void Function(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
  })
  onSave;
  final ClassroomModel classroom;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;

  const ClassQuizConfigScreen({
    super.key,
    required this.onSave,
    required this.classroom,
    this.initialStartTime,
    this.initialEndTime,
  });

  @override
  State<ClassQuizConfigScreen> createState() => _ClassQuizConfigScreenState();
}

class _ClassQuizConfigScreenState extends State<ClassQuizConfigScreen> {
  final formKey = GlobalKey<FormBuilderState>();
  late final ClassQuizConfigController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ClassQuizConfigController(
        classId: widget.classroom.id!,
        context: context,
        initialStartTime: widget.initialStartTime,
        initialEndTime: widget.initialEndTime,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<ClassQuizConfigController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${AppHelper.translate(widget.initialStartTime == null ? 'configure_class' : 'edit_class_config')} ${widget.classroom.name ?? ''}',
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
              key: formKey,
              child: StaggeredGrid.count(
                crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                crossAxisSpacing: kSpacing,
                mainAxisSpacing: kSpacing * 2,
                children: [
                  StaggeredGridTile.fit(
                    crossAxisCellCount: 1,
                    child: FormBuilderDateTimePicker(
                      name: 'start_time',
                      initialValue: widget.initialStartTime,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('start_time').toTitleCase(),
                        hintText: AppHelper.translate('select_start_time').toSentenceCase(),
                      ),
                      style: AppDecoration.inputTextStyle(context),
                      onChanged: (value) => controller.startTime.value = value,
                      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    ),
                  ),
                  StaggeredGridTile.fit(
                    crossAxisCellCount: 1,
                    child: FormBuilderDateTimePicker(
                      name: 'end_time',
                      initialValue: widget.initialEndTime,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('end_time').toTitleCase(),
                        hintText: AppHelper.translate('select_end_time').toSentenceCase(),
                      ),
                      style: AppDecoration.inputTextStyle(context),
                      onChanged: (value) => controller.endTime.value = value,
                      validator: FormBuilderValidators.compose([
                        FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        (value) {
                          if (value != null && controller.startTime.value != null && value.isBefore(controller.startTime.value!)) {
                            return AppHelper.translate('end_time_must_be_after_start_time');
                          }
                          return null;
                        },
                      ]),
                    ),
                  ),
                  StaggeredGridTile.fit(
                    crossAxisCellCount: 2,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: DynamicButton(
                        onTap: () {
                          if (formKey.currentState!.saveAndValidate()) {
                            widget.onSave(
                              widget.classroom.id!,
                              startTime: controller.startTime.value != null ? Timestamp.fromDate(controller.startTime.value!) : null,
                              endTime: controller.endTime.value != null ? Timestamp.fromDate(controller.endTime.value!) : null,
                            );
                            Navigator.pop(context);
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
    );
  }
}
