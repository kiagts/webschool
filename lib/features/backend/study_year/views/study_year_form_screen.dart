import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/study_year_form_controller.dart';

class StudyYearFormScreen extends StatefulWidget {
  final StudyYearModel? studyYear;
  const StudyYearFormScreen({super.key, this.studyYear});

  @override
  State<StudyYearFormScreen> createState() => _StudyYearFormScreenState();
}

class _StudyYearFormScreenState extends State<StudyYearFormScreen> {
  late StudyYearFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudyYearFormController(studyYearData: widget.studyYear));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudyYearFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('study_year_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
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
                      FormBuilderTextField(
                        name: 'name',
                        controller: controller.nameController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate('study_year_name').toTitleCase(),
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
                    ],
                  ),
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
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
