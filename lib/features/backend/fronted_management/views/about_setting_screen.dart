import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/about_page_setting_controller.dart';

class AboutSettingScreen extends StatefulWidget {
  const AboutSettingScreen({super.key});

  @override
  State<AboutSettingScreen> createState() => _AboutSettingScreenState();
}

class _AboutSettingScreenState extends State<AboutSettingScreen> with AutomaticKeepAliveClientMixin {
  late AboutPageSettingController controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AboutPageSettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<AboutPageSettingController>();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing),
      child: form(),
    );
  }

  Widget desktopBuilder() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing * 2),
      child: form(),
    );
  }

  Widget form() => Obx(
    () => FormBuilder(
      key: controller.formKey,
      child: StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing * 2,
        mainAxisSpacing: kSpacing * 2,
        children: [
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: _buildImageField(
              controller.headerImageController,
              controller.headerImage,
              AppHelper.translate('header_image').toTitleCase(),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'main_about_title',
              controller: controller.mainAboutTitleController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('main_about_title').toTitleCase()}*',
                hintText: AppHelper.translate('main_about_title').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'main_about_subtitle',
              controller: controller.mainAboutSubtitleController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('main_about_subtitle').toTitleCase()}*',
                hintText: AppHelper.translate('main_about_subtitle').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'main_about_description',
              controller: controller.mainAboutDescriptionController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('main_about_description').toTitleCase()}*',
                hintText: AppHelper.translate('main_about_description').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 5,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),

          ...controller.aboutItems.asMap().entries.map((entry) {
            final index = entry.key;
            return StaggeredGridTile.fit(
              crossAxisCellCount: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('about_item_${index + 1}').toTitleCase(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'about_item_title_$index',
                    controller: controller.aboutItemTitleControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('about_item_title').toTitleCase()}*',
                      hintText: AppHelper.translate('about_item_title').toTitleCase(),
                      prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'about_item_description_$index',
                    controller: controller.aboutItemDescriptionControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('about_item_description').toTitleCase()}*',
                      hintText: AppHelper.translate('about_item_description').toTitleCase(),
                      prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    maxLines: 3,
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  DynamicButton(
                    onTap: () => _showColorPicker(context, index),
                    builder: (isHovered) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          color: controller.aboutItemColors[index].value,
                        ),
                        SizedBox(width: 5),
                        Text(
                          AppHelper.translate('pick_color').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: Colors.transparent,
                    hoverColor: Colors.transparent,
                    padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
              ),
            );
          }),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: DynamicButton(
              onTap: controller.addAboutItem,
              builder: (isHovered) => Text(
                AppHelper.translate('add_about_item').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: Colors.green,
              hoverColor: Colors.green.withOpacity(0.8),
              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'team_experience_text',
              controller: controller.teamExperienceTextController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('team_experience_text').toTitleCase()}*',
                hintText: AppHelper.translate('team_experience_text').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 5,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: _buildImageField(
              controller.teamExperienceImageController,
              controller.teamExperienceImage,
              AppHelper.translate('team_experience_image').toTitleCase(),
            ),
          ),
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
  );

  Widget _buildImageField(TextEditingController urlController, Rx<XFile?> fileImage, String label) => Column(
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: kSpacing * 2),
      ImageFieldWidget(
        imageUrl: urlController.text,
        fileImage: fileImage.value,
        width: 100,
        height: 100,
        borderRadius: 5,
        onTap: () => AppModal.show(
          context: context,
          builder: (ctx) => ImagePickerSheet(
            cameraTap: () async {
              var getImage = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
              if (getImage != null) fileImage.value = getImage;
              Navigator.pop(ctx);
            },
            galleryTap: () async {
              var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
              if (getImage != null) fileImage.value = getImage;
              Navigator.pop(ctx);
            },
          ),
          alignment: Alignment.bottomCenter,
        ),
      ),
    ],
  );

  void _showColorPicker(BuildContext context, int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate('pick_color').toTitleCase()),
        content: SingleChildScrollView(
          child: BlockPicker(
            pickerColor: controller.aboutItemColors[index].value,
            onColorChanged: (color) => controller.aboutItemColors[index].value = color,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate('done').toTitleCase()),
          ),
        ],
      ),
    );
  }
}
