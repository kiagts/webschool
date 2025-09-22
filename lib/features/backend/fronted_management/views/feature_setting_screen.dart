import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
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

import '../controllers/feature_page_setting_controller.dart';

class FeatureSettingScreen extends StatefulWidget {
  const FeatureSettingScreen({super.key});

  @override
  State<FeatureSettingScreen> createState() => _FeatureSettingScreenState();
}

class _FeatureSettingScreenState extends State<FeatureSettingScreen> with AutomaticKeepAliveClientMixin {
  late FeaturePageSettingController controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    controller = Get.put(FeaturePageSettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<FeaturePageSettingController>();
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
              'header_image',
              controller.headerImageController,
              controller.headerImage,
              AppHelper.translate('header_image').toTitleCase(),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormBuilderTextField(
                  name: 'main_feature_title',
                  controller: controller.mainFeatureTitleController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: '${AppHelper.translate('main_feature_title').toTitleCase()}*',
                    hintText: AppHelper.translate('main_feature_title').toTitleCase(),
                    prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                ),
              ],
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'main_feature_subtitle',
              controller: controller.mainFeatureSubtitleController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('main_feature_subtitle').toTitleCase()}*',
                hintText: AppHelper.translate('main_feature_subtitle').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'main_feature_description',
              controller: controller.mainFeatureDescriptionController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('main_feature_description').toTitleCase()}*',
                hintText: AppHelper.translate('main_feature_description').toTitleCase(),
                prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 5,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),

          ...controller.technologyBeliefs.asMap().entries.map((entry) {
            final index = entry.key;
            return StaggeredGridTile.fit(
              crossAxisCellCount: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${AppHelper.translate('technology_belief').toTitleCase()} ${index + 1}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (controller.technologyBeliefs.length > 1)
                        IconButton(
                          icon: Icon(Icons.delete, color: Colors.red),
                          onPressed: () => controller.removeTechnologyBelief(index),
                        ),
                    ],
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'belief_title_$index',
                    controller: controller.beliefTitleControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('title').toTitleCase()}*',
                      hintText: AppHelper.translate('title').toTitleCase(),
                      prefixIcon: Icon(Remix.star_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'belief_subtitle_$index',
                    controller: controller.beliefSubtitleControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('subtitle').toTitleCase()}*',
                      hintText: AppHelper.translate('subtitle').toTitleCase(),
                      prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'belief_description_$index',
                    controller: controller.beliefDescriptionControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('description').toTitleCase()}*',
                      hintText: AppHelper.translate('description').toTitleCase(),
                      prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    maxLines: 5,
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  _buildImageField(
                    'belief_image_$index',
                    controller.beliefImageControllers[index],
                    controller.beliefImages[index],
                    AppHelper.translate('image').toTitleCase(),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Row(
                    children: [
                      Text(
                        '${AppHelper.translate('background_color').toTitleCase()}*',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(width: kSpacing),
                      GestureDetector(
                        onTap: () => _showColorPicker(context, index),
                        child: Obx(
                          () => Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: controller.beliefColors[index].value,
                              border: Border.all(color: Colors.black),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'team_experience_text',
              controller: controller.teamExperienceTextController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('team_experience_text').toTitleCase()}*',
                hintText: AppHelper.translate('team_experience_text').toTitleCase(),
                prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 5,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: _buildImageField(
              'team_experience_image',
              controller.teamExperienceImageController,
              controller.teamExperienceImage,
              AppHelper.translate('team_experience_image').toTitleCase(),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: DynamicButton(
              onTap: controller.addTechnologyBelief,
              builder: (isHovered) => Text(
                AppHelper.translate('add_technology_belief').toTitleCase(),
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

  Widget _buildImageField(String name, TextEditingController urlController, Rx<XFile?> fileImage, String label) => Column(
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: kSpacing),
      Center(
        child: ImageFieldWidget(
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
            pickerColor: controller.beliefColors[index].value,
            onColorChanged: (color) => controller.beliefColors[index].value = color,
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
