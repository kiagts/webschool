import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/noticeboard_form_controller.dart';

class NoticeboardFormScreen extends StatefulWidget {
  final NoticeBoardModel? noticeboard;
  const NoticeboardFormScreen({super.key, this.noticeboard});

  @override
  State<NoticeboardFormScreen> createState() => _NoticeboardFormScreenState();
}

class _NoticeboardFormScreenState extends State<NoticeboardFormScreen> {
  late NoticeboardFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(NoticeboardFormController(noticeboardData: widget.noticeboard));
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<NoticeboardFormController>();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('noticeboard_form').toTitleCase(),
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
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderTextField(
                              name: 'description',
                              controller: controller.descriptionController,
                              maxLines: 5,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('description').toTitleCase()}*',
                                hintText: AppHelper.translate('type_your_description_here').toSentenceCase(),
                                //prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              ]),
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
                                    Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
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
}
