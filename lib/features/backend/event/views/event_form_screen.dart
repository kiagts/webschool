import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/event_form_controller.dart';

class EventFormScreen extends StatefulWidget {
  final EventModel? event;
  const EventFormScreen({super.key, this.event});

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  late EventFormController controller;
  final FocusNode _tagsFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();

    controller = Get.put(EventFormController(eventData: widget.event));
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<EventFormController>();
      _tagsFocusNode.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('event_form').toTitleCase(),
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
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField()),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderTextField(
                              name: 'title',
                              controller: controller.titleController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('title').toTitleCase()}*',
                                hintText: AppHelper.translate('title').toTitleCase(),
                                prefixIcon: Icon(Remix.text, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              ]),
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildStartDateField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildEndDateField()),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderCheckbox(
                              name: 'is_holiday',
                              title: Text(
                                AppHelper.translate('holiday').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              initialValue: controller.isHoliday.value,
                              onChanged: (value) => controller.isHoliday.value = value ?? false,
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildDescriptionField()),
                          // StaggeredGridTile.fit(
                          //   crossAxisCellCount: 2,
                          //   child: Padding(
                          //     padding: const EdgeInsets.symmetric(vertical: 8),
                          //     child: Text(
                          //       '* ${AppHelper.translate('is_required')}',
                          //       style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          //         fontSize: 13,
                          //         fontWeight: FontWeight.w500,
                          //         fontStyle: FontStyle.italic,
                          //       ),
                          //     ),
                          //   ),
                          // ),
                          // StaggeredGridTile.fit(
                          //   crossAxisCellCount: 2,
                          //   child: Align(
                          //     alignment: Alignment.topRight,
                          //     child: DynamicButton(
                          //       isLoading: controller.isLoading.value,
                          //       onTap: () => controller.save(context: context),
                          //       builder: (isHovered) => Row(
                          //         mainAxisSize: MainAxisSize.min,
                          //         children: [
                          //           Icon(Remix.save_line, color: Colors.white),
                          //           SizedBox(width: 5),
                          //           Text(
                          //             AppHelper.translate('save').toTitleCase(),
                          //             style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          //               fontSize: 13,
                          //               fontWeight: FontWeight.w600,
                          //               color: Colors.white,
                          //             ),
                          //           ),
                          //         ],
                          //       ),
                          //       backgroundColor: Theme.of(context).primaryColor,
                          //       hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                          //       padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                          //       borderRadius: BorderRadius.circular(5),
                          //     ),
                          //   ),
                          // ),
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

  Widget _buildStartDateField() => Obx(
    () => FormBuilderDateTimePicker(
      name: 'start_at',
      initialValue: controller.startAt.value?.toDate(),
      inputType: InputType.both,
      format: DateFormat('dd MMM yyyy, HH:mm'),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('start_at').toTitleCase()}*',
        hintText: AppHelper.translate('select_start_at').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      style: AppDecoration.inputTextStyle(context),
      validator: FormBuilderValidators.compose([
        FormBuilderValidators.required(errorText: AppHelper.translate('required')),
      ]),
      onChanged: (value) {
        if (value != null) {
          controller.startAt.value = Timestamp.fromDate(value);
        }
      },
    ),
  );

  Widget _buildEndDateField() => Obx(
    () => FormBuilderDateTimePicker(
      name: 'end_at',
      initialValue: controller.endAt.value?.toDate(),
      inputType: InputType.both,
      format: DateFormat('dd MMM yyyy, HH:mm'),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('end_at').toTitleCase()}*',
        hintText: AppHelper.translate('select_end_at').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      style: AppDecoration.inputTextStyle(context),
      validator: FormBuilderValidators.compose([
        FormBuilderValidators.required(errorText: AppHelper.translate('required')),
      ]),
      onChanged: (value) {
        if (value != null) {
          controller.endAt.value = Timestamp.fromDate(value);
        }
      },
    ),
  );

  Widget _buildDescriptionField() => CustomTextArea(
    contents: controller.contents,
    isEditing: RxBool(false),
    onSaveContent: controller.onContentSaved,
    submit: () => controller.save(context: context),
    hintText: AppHelper.translate('type_your_question_here'),
  );
}
